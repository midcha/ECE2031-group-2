This is the Lab 1 group 2 Fall 2026 ECE2031 group project.

## Run Instructions
1. Open `vhdl/Peripheral_Full_Project/SCOMP.qpf` in Quartus
2. **Processing → Start Compilation**.
3. **Tools → Programmer** → program the DE10 board

## The Game — "Stop the Timer"

### Stage 1 — Setup / Intro
1. Choose a difficulty with **one switch** (one-hot):
   - `SW9` = extreme, `SW8` = hard, `SW7` = medium, `SW6` = easy
   - The chosen speed is shown on **HEX3..HEX0**.  **Nothing is selected by
     default** — pick a difficulty before flipping SW0 (the display stays blank
     and the game will not start otherwise).
2. Flip **SW0 UP**. The target interval is revealed:
   - **HEX5 HEX4 HEX3** = target low, **HEX2 HEX1 HEX0** = target high
     (each read left-to-right, most-significant digit first)
   - The LEDs show the target window as a bar.
   - The difficulty stays **live** here — flipping `SW9..SW6` updates the
     displayed range *and* the speed the game will start with.
3. Flip **SW0 DOWN**. A **3-2-1** countdown runs on the 7-segment displays and
   the LEDs, then the game begins.

### Stage 2 — Game
- The timer counts up from `0` to the **end interval (1000)**, then wraps back
  to `0`.  Speed depends on the difficulty.
- **HEX3..HEX0** = timer (decimal), **HEX5..HEX4** = score (decimal), the LEDs
  show the timer as a bar.
- Flip **SW0** to reverse the timer.  Every flip adds **1** to the score.
- If **SW0 is flipped while the timer is inside the target interval the game
  ends** — your final score is the number of flips (lower is better).  The
  final score is shown on **HEX3..HEX0**.
- If the timer reaches the end interval without being stopped, the score
  increases by `PENALTY` (default `1`) each time it wraps.
- **SW1** = pause / resume.
- **KEY0** = reset.

### Difficulty table
| Difficulty | Switch | Speed | Target interval |
|------------|--------|-------|-----------------|
| Easy       | SW6    | 8     | 300 – 400       |
| Medium     | SW7    | 16    | 400 – 450       |
| Hard       | SW8    | 32    | 450 – 475       |
| Extreme    | SW9    | 64    | 475 – 480       |

`END_INTERVAL`, the speeds, the target windows and `PENALTY` are constants at
the top of `SCOMP/oscillating_timer_game.asm` and are easy to tune.

## Rebuilding the program
`game.mif` (loaded by `SCOMP.vhd`) is assembled from
`SCOMP/oscillating_timer_game.asm`.  `SCOMP/assemble.py` reproduces the `scasm`
output:

```
python SCOMP/assemble.py SCOMP/oscillating_timer_game.asm vhdl/Peripheral_Full_Project/game.mif
```

## Timer peripheral (`vhdl/Peripheral_Full_Project/peripheral.vhd`)
Register map (base `0x20`):

| Addr | Name     | R/W | Notes |
|------|----------|-----|-------|
| 0x20 | INTERVAL | W   | end interval (loaded on restart) |
| 0x21 | SPEED    | W   | tick rate = `BASE_TICK_HZ * SPEED` |
| 0x22 | MAX      | W   | stop after N intervals (0 = never) |
| 0x23 | CONTROL  | W   | bitfield, see below |
| 0x24 | TIMER    | R   | current position |
| 0x25 | COUNT    | R   | number of end-interval wraps |

CONTROL bits: `0` restart, `1` up, `2` pause, `3` irq, `4` ack, `5` reverse,
`6` **wrap-at-end** (new — wraps to 0 at INTERVAL instead of reversing).

### Roles:
#### VHDL:
- Michael, Vatsal
#### SCOMP: 
- Keshav, Adwaith
#### Presentation:
- Kyle
  
Proposal Presentation
- https://docs.google.com/presentation/d/1n0HdXixiuuiyTnLI0xJ9w4RBIkjfeV8FWegOkHZpdGA/edit?usp=sharing
Register Map:
- https://docs.google.com/document/d/1HNHSyZNGuedJ9TifIv2WRdGaRn7_qcLpz5bZ80bw8bg/edit?usp=sharing
