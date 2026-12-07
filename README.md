# Stop the Timer

ECE 2031 Lab 1, Group 2, Fall 2026. The project adds a programmable timer to
SCOMP on the DE10. The demo is a game about catching the timer inside a target
range with as few points as possible.

## Run the demo

1. Open `vhdl/Peripheral_Full_Project/SCOMP.qpf` in Quartus.
2. Choose **Processing → Start Compilation**.
3. Open **Tools → Programmer** and program the DE10.

## Play

1. Select a difficulty using SW6 through SW9. If several are on, the highest
   numbered switch wins. HEX3..HEX0 shows the speed in hex, or zero when none
   of the difficulty switches are on.
2. With a difficulty selected, move SW0 from down to up to show the target.
   HEX5..HEX3 shows the lower bound and HEX2..HEX0 shows the upper bound.
   You can still change difficulty during the preview. The LED preview rounds
   both bounds down to multiples of 100, so a narrow target can leave all the LEDs off.
3. With a difficulty selected, move SW0 back down to start the 3-2-1 countdown.
   The timer then starts counting up from zero.

| Difficulty | Switch | Speed (decimal) | Target range |
|------------|--------|-----------------|--------------|
| Easy       | SW6    | 8               | 300–400      |
| Medium     | SW7    | 16              | 400–450      |
| Hard       | SW8    | 32              | 450–475      |
| Extreme    | SW9    | 64              | 475–480      |

- Move SW0 from down to up to make an attempt and add one point. If the timer
  reading is in the target range, including either bound, the round ends.
  Otherwise the game requests a reverse, which takes effect between the timer's endpoints.
- Move SW1 from down to up to toggle pause. Move it down again before the
  next toggle. KEY0 resets the game.
- Each observed change in `COUNT` adds `PENALTY` points (1 by default). The
  peripheral increments `COUNT` when an upward count wraps from 1000 to zero.

During play, HEX3..HEX0 shows the timer in decimal, HEX5..HEX4 shows the last
two score digits, and the LED bar lights one LED per 100 timer counts. At the
end, HEX3..HEX0 shows the final score and the LEDs blink.

The interval, penalty, speeds, and targets are listed under **Game settings**
in [oscillating_timer_game.asm](SCOMP/oscillating_timer_game.asm).

## Rebuild the demo image

Run this from the repository root to assemble the `game.mif` loaded by
`SCOMP.vhd`.

```
python SCOMP/assemble.py SCOMP/oscillating_timer_game.asm vhdl/Peripheral_Full_Project/game.mif
```

## Use the timer from another program

[timer_api.asm](SCOMP/timer_api.asm) provides routines for the timer. Start
your own program at address 0 and use `CALL` for the library routines. Your
program and the library share a symbol table, so give your labels distinct names.

Build the [debug example](SCOMP/timer_debug.asm) from the repository root. It
shows the timer position on HEX3..HEX0 and the count on HEX5..HEX4, both in hex.

```
python SCOMP/assemble.py SCOMP/timer_debug.asm timer_debug.mif --library SCOMP/timer_api.asm
```

Substitute your own source and output filenames for another program. For a
separate DE10 build, put your MIF inside a copy of the Quartus project and
set `init_file` in that copy's `SCOMP.vhd` to your MIF filename.

Call `InitTimer` at startup. Set configuration words with `STORE` before the
call. By default, the timer starts up from zero and oscillates. Use 0 for
`StartDirection` to start down from the interval. A nonzero `ConfigWrap` selects
wrap mode. `ResetTimer` reads both settings again.

| Routine | Inputs and effects |
|---------|--------------------|
| `InitTimer` | Applies `ConfigInterval` (100), `ConfigSpeed` (40), and `ConfigMax` (0, unlimited) and starts the timer. |
| `SetInterval` | Writes `ConfigInterval`. The new interval takes effect on `ResetTimer`. |
| `SetSpeed`, `SetMax` | Write `ConfigSpeed` or `ConfigMax` for immediate effect. |
| `ResetTimer` | Reloads the last written interval, clears the count and poll history, and preserves the pause setting. |
| `PauseTimer`, `ResumeTimer`, `ReverseTimer` | Pause, resume, or reverse the timer. Reverse takes effect only between endpoints. |
| `ReadTimer`, `ReadCount` | Return the position or count in AC and in `CurrentTimer` or `CompletedIntervals`, respectively. |
| `PollTimerEvent` | Stores the latest count in `CompletedIntervals`. Returns 1 in AC and `EventOccurred` if the count changed since the last poll or restart, and 0 otherwise. |
| `IncreaseSpeed`, `DecreaseSpeed` | Add 1 up to `MaxSpeed`, or subtract `SpeedDrop` down to `MinSpeed`. Use these helpers with `0 <= MinSpeed <= ConfigSpeed <= MaxSpeed <= 32767` and `1 <= SpeedDrop <= 32767`. |

Calls may change AC. Keep timer control writes in the API so it can preserve
pause and wrap settings across commands.

## Timer registers

The timer in [peripheral.vhd](vhdl/Peripheral_Full_Project/peripheral.vhd)
uses I/O addresses starting at `0x20`.

| Addr | Name     | R/W | Notes |
|------|----------|-----|-------|
| 0x20 | INTERVAL | W   | end interval (loaded on restart) |
| 0x21 | SPEED    | W   | running rate is `BASE_TICK_HZ * SPEED`, capped at one step per input clock |
| 0x22 | MAX      | W   | stop after N intervals (0 = never) |
| 0x23 | CONTROL  | W   | restart, direction, pause, reverse, and wrap bits |
| 0x24 | TIMER    | R   | current position |
| 0x25 | COUNT    | R   | endpoint arrivals in oscillate mode, upward wraps in wrap mode |

In `CONTROL`, bit 0 restarts the timer and bit 1 selects the direction on
restart (1 for up, 0 for down). Bit 2 pauses the timer, bit 5 requests a reverse,
and bit 6 selects wrap mode. Each write sets the pause and wrap bits. Bits 3
and 4 are reserved.

## Team

- VHDL — Michael, Vatsal
- SCOMP — Keshav, Adwaith
- Presentation — Kyle

[Proposal presentation](https://docs.google.com/presentation/d/1n0HdXixiuuiyTnLI0xJ9w4RBIkjfeV8FWegOkHZpdGA/edit?usp=sharing) ·
[Register map](https://docs.google.com/document/d/1HNHSyZNGuedJ9TifIv2WRdGaRn7_qcLpz5bZ80bw8bg/edit?usp=sharing)
