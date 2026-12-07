#!/usr/bin/env python3
"""Minimal SCOMP assembler.

Reproduces the output of the ECE2031 `scasm` assembler (scasm.cfg) closely
enough to regenerate game.mif from an .asm source without scasm installed.

Supported directives:  ORG, EQU, DW
Supported mnemonics:   NOP LOAD STORE LOADI ADD SUB ADDI AND OR XOR SHIFT
                       JUMP JNEG JPOS JZERO JNZ CALL RETURN IN OUT

Usage:
    python assemble.py input.asm output.mif [--library routines.asm]
"""

import argparse
import re
from pathlib import Path

OPCODES = {
    "NOP": 0x00,
    "LOAD": 0x01,
    "STORE": 0x02,
    "LOADI": 0x03,
    "ADD": 0x04,
    "SUB": 0x05,
    "ADDI": 0x06,
    "AND": 0x07,
    "OR": 0x08,
    "XOR": 0x09,
    "SHIFT": 0x0A,
    "JUMP": 0x0B,
    "JNEG": 0x0C,
    "JPOS": 0x0D,
    "JZERO": 0x0E,
    "JNZ": 0x0F,
    "CALL": 0x10,
    "RETURN": 0x11,
    "IN": 0x12,
    "OUT": 0x13,
}

# Instructions whose single operand is an 11-bit address / immediate.
ADDR_OPS = {
    "LOAD", "STORE", "LOADI", "ADD", "SUB", "ADDI", "AND", "OR", "XOR",
    "JUMP", "JNEG", "JPOS", "JZERO", "JNZ", "CALL", "IN", "OUT",
}

ADDRBITS = 11
WORDBITS = 16
DEPTH = 2048


def parse_number(tok):
    t = tok.strip()
    neg = False
    if t.startswith("-"):
        neg = True
        t = t[1:]
    elif t.startswith("+"):
        t = t[1:]
    up = t.upper()
    if up.startswith("&H"):
        v = int(t[2:], 16)
    elif up.startswith("&B"):
        v = int(t[2:], 2)
    elif up.startswith("0X"):
        v = int(t, 16)
    else:
        v = int(t, 10)
    return -v if neg else v


def strip_comment(line):
    idx = line.find(";")
    if idx >= 0:
        return line[:idx]
    return line


def split_label(code):
    """Return (label, remainder). Label may be None."""
    if ":" in code:
        label, rest = code.split(":", 1)
        label = label.strip()
        if label and re.match(r"^[A-Za-z_][A-Za-z0-9_]*$", label):
            return label, rest
    return None, code


def parse_asm(text):
    """Return list of (raw_line, label, mnemonic, operands)."""
    lines = []
    for raw in text.splitlines():
        code = strip_comment(raw)
        if not code.strip():
            continue
        label, rest = split_label(code)
        rest = rest.strip()
        if not rest:
            lines.append((raw.rstrip(), label, None, []))
            continue
        parts = re.split(r"[,\s]+", rest)
        mnemonic = parts[0].upper()
        operands = [p for p in parts[1:] if p]
        lines.append((raw.rstrip(), label, mnemonic, operands))
    return lines


def assemble(text):
    lines = parse_asm(text)

    # ---- pass 1: assign addresses / resolve symbols ----
    symbols = {}
    addr = 0
    addr_of = []  # (index, address) for emitting lines
    occupied = set()
    for i, (raw, label, mnem, ops) in enumerate(lines):
        if mnem == "ORG":
            addr = resolve(ops[0], symbols)
            continue
        if label in symbols:
            raise ValueError(f"duplicate symbol: {label}")
        if mnem == "EQU":
            if not label:
                raise ValueError(f"EQU without label: {raw}")
            symbols[label] = resolve(ops[0], symbols)
            continue
        if label:
            symbols[label] = addr
        if mnem is None:
            continue
        if not 0 <= addr < DEPTH:
            raise ValueError(f"address {addr} is outside SCOMP memory (0..{DEPTH - 1}): {raw}")
        if addr in occupied:
            raise ValueError(f"address {addr} is assigned twice: {raw}")
        occupied.add(addr)
        addr_of.append((i, addr))
        addr += 1

    # ---- pass 2: encode ----
    out = []
    for i, a in addr_of:
        raw, label, mnem, ops = lines[i]
        out.append((a, encode(mnem, ops, symbols), raw))
    return out


def resolve(tok, symbols):
    if tok in symbols:
        return symbols[tok]
    return parse_number(tok)


def encode(mnem, ops, symbols):
    if mnem == "DW":
        return resolve(ops[0], symbols) & 0xFFFF
    if mnem == "NOP":
        return 0x0000
    if mnem == "RETURN":
        return (OPCODES["RETURN"] << ADDRBITS) & 0xFFFF
    if mnem == "SHIFT":
        v = resolve(ops[0], symbols)
        sign = 1 if v < 0 else 0
        mag = abs(v) & 0x0F
        return ((OPCODES["SHIFT"] << ADDRBITS) | (sign << 4) | mag) & 0xFFFF
    if mnem in ADDR_OPS:
        v = resolve(ops[0], symbols)
        return ((OPCODES[mnem] << ADDRBITS) | (v & 0x7FF)) & 0xFFFF
    raise ValueError(f"unknown mnemonic: {mnem}")


def format_mif(words):
    lines = []
    lines.append("WIDTH=16;")
    lines.append(f"DEPTH={DEPTH};")
    lines.append("")
    lines.append("ADDRESS_RADIX=HEX;")
    lines.append("DATA_RADIX=HEX;")
    lines.append("")
    lines.append("CONTENT BEGIN")
    next_addr = 0
    for a, w, raw in words:
        lines.append(f"{a:04X}: {w:04X}; -- {raw}")
        next_addr = max(next_addr, a + 1)
    if next_addr <= DEPTH - 1:
        lines.append(f"[{next_addr:04X}..{DEPTH - 1:04X}] : 0000; -- [empty memory]")
    lines.append("END;")
    return "\n".join(lines) + "\n"


def main():
    parser = argparse.ArgumentParser(description="Assemble SCOMP source into a Quartus MIF.")
    parser.add_argument("input", type=Path, help="program source containing the entry point")
    parser.add_argument("output", type=Path, help="MIF to write")
    parser.add_argument(
        "--library", type=Path, action="append", default=[],
        help="assembly source to append after the program",
    )
    args = parser.parse_args()

    try:
        sources = [args.input, *args.library]
        source = "\n".join(path.read_text(encoding="utf-8") for path in sources)
        mif = format_mif(assemble(source))
        with args.output.open("w", encoding="utf-8", newline="\n") as output:
            output.write(mif)
    except (OSError, ValueError) as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()
