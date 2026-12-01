; ============================================================================
; ECE 2031 - "Stop the Timer"  (SCOMP game)
; Group 2  -  overhauled game
;
; ----------------------------------------------------------------------------
; STAGE 1 - INTRO / SETUP
;   SW9 = extreme, SW8 = hard, SW7 = medium, SW6 = easy  (one-hot difficulty)
;   No difficulty is selected by default - the player must pick one.
;   The selected speed is shown on HEX3..HEX0.
;   Flip SW0 UP  -> the target interval is revealed on the 7-segment displays
;                   (HEX5 HEX4 HEX3 = low, HEX2 HEX1 HEX0 = high) and the
;                   target window is shown as a bar on the LEDs.  The
;                   difficulty stays live here: changing SW9..SW6 updates the
;                   displayed range and the speed the game will start with.
;   Flip SW0 DOWN -> a 3-2-1 countdown runs (7-segment + LEDs) and the game
;                   begins.
;
; STAGE 2 - GAME
;   The timer counts up from 0 to END_INTERVAL (1000) then wraps back to 0.
;   Timer  -> HEX3..HEX0 (decimal)  and the LED bar
;   Score  -> HEX5..HEX4 (decimal)
;   Flipping SW0 reverses the timer and adds 1 to the score.  If SW0 is
;   flipped while the timer is inside [low, high] the game ends; the final
;   score is shown (lower is better).  Each time the timer reaches
;   END_INTERVAL without being stopped the score increases by PENALTY.
;   SW1 = pause / resume.   KEY0 = reset.
;
; ----------------------------------------------------------------------------
; SCOMP timer-peripheral register map (BASE_ADDR = 0x20)
;   0x20 INTERVAL (end interval, write)      0x24 TIMER  (position, read)
;   0x21 SPEED    (write)                     0x25 COUNT  (wraps, read)
;   0x22 MAX      (write)
;   0x23 CONTROL  (bitfield, write)
;        bit0 restart, bit1 up, bit2 pause, bit3 irq,
;        bit4 ack, bit5 reverse, bit6 wrap-at-end (new)
; ============================================================================

ORG 0

START:
    CALL INIT_GAME

; ----------------------------------------------------------------------------
; State dispatch: 0 setup, 1 reveal, 2 countdown, 3 play, 4 over
; ----------------------------------------------------------------------------
MAIN_LOOP:
    LOAD STATE
    JZERO ST_SETUP
    SUB ONE
    JZERO ST_REVEAL
    SUB ONE
    JZERO ST_COUNTDOWN
    SUB ONE
    JZERO ST_PLAY
    JUMP ST_OVER

; ============================================================================
; STAGE 1 : SETUP  - choose difficulty
; ============================================================================
ST_SETUP:
    CALL APPLY_DIFFICULTY

    ; show the chosen speed, or blank if no difficulty is selected
    LOAD DIFF_VALID
    JZERO SETUP_BLANK
    LOAD SPEED
    OUT HEX_RIGHT
    JUMP SETUP_SHOWN
SETUP_BLANK:
    LOADI 0
    OUT HEX_RIGHT
SETUP_SHOWN:
    LOADI 0
    OUT HEX_LEFT
    LOADI 0
    OUT LEDS

    ; SW0 rising edge -> reveal the target (only with a valid difficulty)
    IN SW
    STORE SWITCHES
    LOAD SWITCHES
    AND SW0_BIT
    STORE CUR_SW0
    JZERO SETUP_PREV
    LOAD PREV_SW0
    JPOS SETUP_PREV
    LOAD DIFF_VALID
    JZERO SETUP_PREV
    LOADI 1
    STORE STATE
SETUP_PREV:
    LOAD CUR_SW0
    STORE PREV_SW0
    JUMP MAIN_LOOP

; ============================================================================
; STAGE 1 : REVEAL  - show the target interval
;   Difficulty (SW9..SW6) stays live here, so changing it updates the target
;   range on the displays and the speed that the game will start with.
; ============================================================================
ST_REVEAL:
    CALL APPLY_DIFFICULTY
    LOAD DIFF_VALID
    JZERO REVEAL_BLANK
    CALL SHOW_TARGET
    CALL SHOW_TARGET_LEDS
    JUMP REVEAL_READSW
REVEAL_BLANK:
    LOADI 0
    OUT HEX_RIGHT
    OUT HEX_LEFT
    LOADI 0
    OUT LEDS
REVEAL_READSW:
    IN SW
    STORE SWITCHES
    LOAD SWITCHES
    AND SW0_BIT
    STORE CUR_SW0
    JNZ REVEAL_PREV          ; still up -> wait
    LOAD PREV_SW0
    JZERO REVEAL_PREV        ; already down -> wait
    ; falling edge -> start the countdown (only with a valid difficulty)
    LOAD DIFF_VALID
    JZERO REVEAL_PREV
    LOADI 3
    STORE COUNTDOWN
    LOADI 2
    STORE STATE
REVEAL_PREV:
    LOAD CUR_SW0
    STORE PREV_SW0
    JUMP MAIN_LOOP

; ============================================================================
; STAGE 1 : COUNTDOWN  - 3, 2, 1
; ============================================================================
ST_COUNTDOWN:
    CALL SHOW_COUNTDOWN
    CALL DELAY
    LOAD COUNTDOWN
    ADDI -1
    STORE COUNTDOWN
    JNZ COUNTDOWN_LOOP

    ; countdown finished -> start the timer and the game
    LOADI 0
    STORE PAUSE_MASK
    LOADI CMD_START
    OUT PT_CONTROL

    LOADI 0
    STORE SCORE
    IN PT_COUNT
    STORE PREV_COUNT
    IN SW
    AND SW0_BIT
    STORE PREV_SW0
    IN SW
    AND SW1_BIT
    STORE PREV_SW1
    LOADI 3
    STORE STATE
COUNTDOWN_LOOP:
    JUMP MAIN_LOOP

; ============================================================================
; STAGE 2 : PLAY
; ============================================================================
ST_PLAY:
    IN PT_TIMER
    STORE CUR_TIMER
    IN PT_COUNT
    STORE CUR_COUNT
    SUB PREV_COUNT
    JZERO PLAY_NO_PEN
    ; the timer wrapped at the end interval -> penalty
    LOAD SCORE
    ADDI PENALTY
    STORE SCORE
    LOAD CUR_COUNT
    STORE PREV_COUNT
PLAY_NO_PEN:
    IN SW
    STORE SWITCHES

    ; SW1 -> pause / resume
    LOAD SWITCHES
    AND SW1_BIT
    STORE CUR_SW1
    JZERO PLAY_SW1_PREV
    LOAD PREV_SW1
    JPOS PLAY_SW1_PREV
    CALL TOGGLE_PAUSE
PLAY_SW1_PREV:
    LOAD CUR_SW1
    STORE PREV_SW1

    ; SW0 -> flip (reverse) / end the game
    LOAD SWITCHES
    AND SW0_BIT
    STORE CUR_SW0
    JZERO PLAY_SW0_PREV
    LOAD PREV_SW0
    JPOS PLAY_SW0_PREV
    CALL HANDLE_FLIP
PLAY_SW0_PREV:
    LOAD CUR_SW0
    STORE PREV_SW0

    CALL SHOW_TIMER
    CALL SHOW_SCORE
    CALL SHOW_TIMER_LEDS
    JUMP MAIN_LOOP

; ============================================================================
; STAGE 2 : OVER  - show the final score
; ============================================================================
ST_OVER:
    CALL SHOW_SCORE4
    LOADI 0
    OUT HEX_LEFT
    CALL BLINK_LEDS
    JUMP MAIN_LOOP

; ============================================================================
; HANDLE_FLIP : SW0 was flipped.  +1 score; end the game if inside the target,
;               otherwise reverse the timer.
; ============================================================================
HANDLE_FLIP:
    LOAD SCORE
    ADDI 1
    STORE SCORE

    LOAD CUR_TIMER
    SUB TARGET_LOW
    JNEG FLIP_OUT
    LOAD TARGET_HIGH
    SUB CUR_TIMER
    JNEG FLIP_OUT

    ; inside the target -> game over
    LOADI 4
    STORE STATE
    CALL DEBOUNCE
    RETURN

FLIP_OUT:
    LOAD PAUSE_MASK
    ADDI CMD_REVERSE
    ADDI WRAP_BIT
    OUT PT_CONTROL
    CALL DEBOUNCE
    RETURN

; ============================================================================
; TOGGLE_PAUSE : SW1 toggles the peripheral pause bit.
; ============================================================================
TOGGLE_PAUSE:
    LOAD PAUSE_MASK
    JZERO PAUSE_ON
    ; currently paused -> resume
    LOADI 0
    STORE PAUSE_MASK
    ADDI WRAP_BIT
    OUT PT_CONTROL
    CALL DEBOUNCE
    RETURN
PAUSE_ON:
    LOADI CMD_PAUSE
    STORE PAUSE_MASK
    ADDI WRAP_BIT
    OUT PT_CONTROL
    CALL DEBOUNCE
    RETURN

; ============================================================================
; APPLY_DIFFICULTY : read the switches, then load the timer peripheral with the
;                    matching speed / end interval.
; ============================================================================
APPLY_DIFFICULTY:
    CALL READ_DIFFICULTY
    LOAD END_INTERVAL
    OUT PT_INTERVAL
    LOADI 0
    OUT PT_MAX
    LOAD SPEED
    OUT PT_SPEED
    RETURN

; ============================================================================
; READ_DIFFICULTY : decode SW9..SW6 (one-hot) into SPEED and TARGET_LOW/HIGH.
;                   SW9 = extreme, SW8 = hard, SW7 = medium, SW6 = easy.
;                   If no difficulty switch is on, DIFF_VALID is cleared and
;                   SPEED/TARGET are left unchanged (nothing is defaulted).
; ============================================================================
READ_DIFFICULTY:
    IN SW
    AND DIFF_MASK
    STORE DIFF_BITS
    LOADI 1
    STORE DIFF_VALID
    LOAD DIFF_BITS
    AND SW9_BIT
    JNZ DIFF_EXTREME
    LOAD DIFF_BITS
    AND SW8_BIT
    JNZ DIFF_HARD
    LOAD DIFF_BITS
    AND SW7_BIT
    JNZ DIFF_MEDIUM
    LOAD DIFF_BITS
    AND SW6_BIT
    JNZ DIFF_EASY
    LOADI 0
    STORE DIFF_VALID
    RETURN

DIFF_EASY:
    LOADI 0
    STORE DIFFICULTY
    LOAD SPD_EASY
    STORE SPEED
    LOAD TGT_LO_EASY
    STORE TARGET_LOW
    LOAD TGT_HI_EASY
    STORE TARGET_HIGH
    RETURN

DIFF_MEDIUM:
    LOADI 1
    STORE DIFFICULTY
    LOAD SPD_MEDIUM
    STORE SPEED
    LOAD TGT_LO_MEDIUM
    STORE TARGET_LOW
    LOAD TGT_HI_MEDIUM
    STORE TARGET_HIGH
    RETURN

DIFF_HARD:
    LOADI 2
    STORE DIFFICULTY
    LOAD SPD_HARD
    STORE SPEED
    LOAD TGT_LO_HARD
    STORE TARGET_LOW
    LOAD TGT_HI_HARD
    STORE TARGET_HIGH
    RETURN

DIFF_EXTREME:
    LOADI 3
    STORE DIFFICULTY
    LOAD SPD_EXTREME
    STORE SPEED
    LOAD TGT_LO_EXTREME
    STORE TARGET_LOW
    LOAD TGT_HI_EXTREME
    STORE TARGET_HIGH
    RETURN

; ============================================================================
; DISPLAY ROUTINES
; ============================================================================

; --- timer on HEX3..HEX0 as 4 decimal digits (HEX3 most significant) ---
SHOW_TIMER:
    LOAD CUR_TIMER
    STORE BCD_IN
    CALL BIN_TO_BCD
    CALL PACK_BCD4
    LOAD BCD_OUT
    OUT HEX_RIGHT
    RETURN

; --- score on HEX5..HEX4 as 2 decimal digits (HEX5 most significant) ---
SHOW_SCORE:
    LOAD SCORE
    STORE BCD_IN
    CALL BIN_TO_BCD
    CALL PACK_BCD2
    LOAD BCD2_OUT
    OUT HEX_LEFT
    RETURN

; --- final score on HEX3..HEX0 as 4 decimal digits ---
SHOW_SCORE4:
    LOAD SCORE
    STORE BCD_IN
    CALL BIN_TO_BCD
    CALL PACK_BCD4
    LOAD BCD_OUT
    OUT HEX_RIGHT
    RETURN

; --- target low/high (3 digits each) on the 7-segment displays ---
;     HEX5 HEX4 HEX3 = low   (low hundreds, low tens, low ones)
;     HEX2 HEX1 HEX0 = high  (high hundreds, high tens, high ones)
SHOW_TARGET:
    LOAD TARGET_LOW
    STORE BCD_IN
    CALL BIN_TO_BCD
    LOAD BCD_H
    STORE L_HH
    LOAD BCD_T
    STORE L_TT
    LOAD BCD_O
    STORE L_OO

    LOAD TARGET_HIGH
    STORE BCD_IN
    CALL BIN_TO_BCD

    ; HEX5 HEX4 = low hundreds, low tens
    LOAD L_HH
    SHIFT 4
    OR L_TT
    OUT HEX_LEFT

    ; HEX3 HEX2 HEX1 HEX0 = low ones, high hundreds, high tens, high ones
    LOAD L_OO
    SHIFT 12
    STORE TMP
    LOAD BCD_H
    SHIFT 8
    OR TMP
    STORE TMP
    LOAD BCD_T
    SHIFT 4
    OR TMP
    STORE TMP
    LOAD BCD_O
    OR TMP
    OUT HEX_RIGHT
    RETURN

; --- countdown digit on all six 7-segment displays + LEDs ---
SHOW_COUNTDOWN:
    LOAD COUNTDOWN
    SHIFT 12
    STORE TMP
    LOAD COUNTDOWN
    SHIFT 8
    OR TMP
    STORE TMP
    LOAD COUNTDOWN
    SHIFT 4
    OR TMP
    STORE TMP
    LOAD COUNTDOWN
    OR TMP
    OUT HEX_RIGHT

    LOAD COUNTDOWN
    SHIFT 4
    OR COUNTDOWN
    OUT HEX_LEFT

    LOAD COUNTDOWN
    SUB THREE
    JZERO CD_LED3
    LOAD COUNTDOWN
    SUB TWO
    JZERO CD_LED2
    LOADI 7
    OUT LEDS
    RETURN
CD_LED2:
    LOADI 63
    OUT LEDS
    RETURN
CD_LED3:
    LOADI 511
    OUT LEDS
    RETURN

; --- timer position as a 10-LED bar ---
SHOW_TIMER_LEDS:
    LOAD CUR_TIMER
    CALL DIV100_BAR
    LOAD BAR
    CALL MASK_FROM_BAR
    LOAD LED_MASK
    OUT LEDS
    RETURN

; --- target window as a 10-LED bar ---
SHOW_TARGET_LEDS:
    LOAD TARGET_LOW
    CALL DIV100_BAR
    LOAD BAR
    CALL MASK_FROM_BAR
    LOAD LED_MASK
    STORE LOW_MASK
    LOAD TARGET_HIGH
    CALL DIV100_BAR
    LOAD BAR
    CALL MASK_FROM_BAR
    LOAD LED_MASK
    XOR LOW_MASK
    OUT LEDS
    RETURN

; ============================================================================
; MATH HELPERS
; ============================================================================

; --- binary -> 4 BCD digits (BCD_TH BCD_H BCD_T BCD_O) ---
BIN_TO_BCD:
    LOAD BCD_IN
    STORE BCD_R
    LOADI 0
    STORE BCD_TH
TH_LOOP:
    LOAD BCD_R
    SUB C1000
    JNEG TH_DONE
    STORE BCD_R
    LOAD BCD_TH
    ADDI 1
    STORE BCD_TH
    JUMP TH_LOOP
TH_DONE:
    LOADI 0
    STORE BCD_H
H_LOOP:
    LOAD BCD_R
    SUB C100
    JNEG H_DONE
    STORE BCD_R
    LOAD BCD_H
    ADDI 1
    STORE BCD_H
    JUMP H_LOOP
H_DONE:
    LOADI 0
    STORE BCD_T
T_LOOP:
    LOAD BCD_R
    SUB C10
    JNEG T_DONE
    STORE BCD_R
    LOAD BCD_T
    ADDI 1
    STORE BCD_T
    JUMP T_LOOP
T_DONE:
    LOAD BCD_R
    STORE BCD_O
    RETURN

; --- pack BCD_TH BCD_H BCD_T BCD_O -> BCD_OUT (nibble per digit) ---
PACK_BCD4:
    LOAD BCD_TH
    SHIFT 12
    STORE BCD_OUT
    LOAD BCD_H
    SHIFT 8
    OR BCD_OUT
    STORE BCD_OUT
    LOAD BCD_T
    SHIFT 4
    OR BCD_OUT
    STORE BCD_OUT
    LOAD BCD_O
    OR BCD_OUT
    STORE BCD_OUT
    RETURN

; --- pack BCD_T BCD_O -> BCD2_OUT (HEX5 = tens, HEX4 = ones) ---
PACK_BCD2:
    LOAD BCD_T
    SHIFT 4
    OR BCD_O
    STORE BCD2_OUT
    RETURN

; --- AC / 100 -> BAR (0..10) ---
DIV100_BAR:
    STORE DIV_TMP
    LOADI 0
    STORE BAR
DIV_LOOP:
    LOAD DIV_TMP
    SUB C100
    JNEG DIV_DONE
    STORE DIV_TMP
    LOAD BAR
    ADDI 1
    STORE BAR
    JUMP DIV_LOOP
DIV_DONE:
    RETURN

; --- AC (bar 0..10) -> LED_MASK = (1 << bar) - 1 ---
MASK_FROM_BAR:
    STORE BAR_CNT
    LOADI 0
    STORE LED_MASK
MASK_LOOP:
    LOAD BAR_CNT
    JZERO MASK_DONE
    LOAD LED_MASK
    SHIFT 1
    ADDI 1
    STORE LED_MASK
    LOAD BAR_CNT
    ADDI -1
    STORE BAR_CNT
    JUMP MASK_LOOP
MASK_DONE:
    RETURN

; ============================================================================
; DELAYS
; ============================================================================

; --- ~0.18 s busy wait ---
DELAY:
    LOADI 20
    STORE D1
D1_LOOP:
    LOADI 50
    STORE D2
D2_LOOP:
    LOADI 150
    STORE D3
D3_LOOP:
    LOAD D3
    ADDI -1
    STORE D3
    JNZ D3_LOOP
    LOAD D2
    ADDI -1
    STORE D2
    JNZ D2_LOOP
    LOAD D1
    ADDI -1
    STORE D1
    JNZ D1_LOOP
    RETURN

; --- ~9 ms switch debounce ---
DEBOUNCE:
    LOADI 50
    STORE D2
DB_LOOP:
    LOADI 150
    STORE D3
DB_INNER:
    LOAD D3
    ADDI -1
    STORE D3
    JNZ DB_INNER
    LOAD D2
    ADDI -1
    STORE D2
    JNZ DB_LOOP
    RETURN

; --- flash all LEDs once (game over) ---
BLINK_LEDS:
    LOAD BLINK_STATE
    JZERO BLINK_OFF
    LOADI 0
    STORE BLINK_STATE
    LOADI 0
    OUT LEDS
    JUMP BLINK_DELAY
BLINK_OFF:
    LOADI 1
    STORE BLINK_STATE
    LOADI 1023
    OUT LEDS
BLINK_DELAY:
    CALL DELAY
    RETURN

; ============================================================================
; INIT
; ============================================================================
INIT_GAME:
    LOADI 0
    STORE STATE
    STORE SCORE
    STORE SWITCHES
    STORE CUR_SW0
    STORE PREV_SW0
    STORE CUR_SW1
    STORE PREV_SW1
    STORE CUR_TIMER
    STORE CUR_COUNT
    STORE PREV_COUNT
    STORE PAUSE_MASK
    STORE DIFFICULTY
    STORE DIFF_BITS
    STORE DIFF_VALID
    STORE COUNTDOWN
    STORE BLINK_STATE
    STORE SPEED
    STORE TARGET_LOW
    STORE TARGET_HIGH

    ; the peripheral is configured by APPLY_DIFFICULTY once a difficulty is
    ; picked; nothing is selected by default
    LOAD END_INTERVAL
    OUT PT_INTERVAL
    LOADI 0
    OUT PT_MAX
    LOADI 0
    OUT PT_SPEED
    RETURN

; ============================================================================
; GAME PARAMETERS
; ============================================================================
END_INTERVAL:    DW 1000   ; timer wraps back to 0 here
PENALTY:         EQU 1     ; score added each time the end interval is reached

SPD_EASY:        DW 16
SPD_MEDIUM:      DW 64
SPD_HARD:        DW 256
SPD_EXTREME:     DW 1024

TGT_LO_EASY:     DW 300
TGT_HI_EASY:     DW 400
TGT_LO_MEDIUM:   DW 400
TGT_HI_MEDIUM:   DW 450
TGT_LO_HARD:     DW 450
TGT_HI_HARD:     DW 475
TGT_LO_EXTREME:  DW 475
TGT_HI_EXTREME:  DW 480

C1000:           DW 1000
C100:            DW 100
C10:             DW 10
ONE:             DW 1
TWO:             DW 2
THREE:           DW 3

; masks (memory operands for AND / OR / XOR)
SW0_BIT:         DW 1
SW1_BIT:         DW 2
SW6_BIT:         DW 64
SW7_BIT:         DW 128
SW8_BIT:         DW 256
SW9_BIT:         DW 512
DIFF_MASK:       DW 960     ; SW9..SW6  (0x3C0)

; ============================================================================
; RUNTIME STATE
; ============================================================================
STATE:        DW 0
SCORE:        DW 0
SWITCHES:     DW 0
CUR_SW0:      DW 0
PREV_SW0:     DW 0
CUR_SW1:      DW 0
PREV_SW1:     DW 0
CUR_TIMER:    DW 0
CUR_COUNT:    DW 0
PREV_COUNT:   DW 0
PAUSE_MASK:   DW 0
DIFFICULTY:   DW 0
DIFF_BITS:    DW 0
DIFF_VALID:   DW 0
COUNTDOWN:    DW 0
SPEED:        DW 0
TARGET_LOW:   DW 0
TARGET_HIGH:  DW 0
BLINK_STATE:  DW 0

BCD_IN:       DW 0
BCD_R:        DW 0
BCD_TH:       DW 0
BCD_H:        DW 0
BCD_T:        DW 0
BCD_O:        DW 0
BCD_OUT:      DW 0
BCD2_OUT:     DW 0
L_HH:         DW 0
L_TT:         DW 0
L_OO:         DW 0
BAR:          DW 0
BAR_CNT:      DW 0
LED_MASK:     DW 0
LOW_MASK:     DW 0
DIV_TMP:      DW 0
TMP:          DW 0
D1:           DW 0
D2:           DW 0
D3:           DW 0

; ============================================================================
; I/O ADDRESSES
; ============================================================================
SW:           EQU 0
LEDS:         EQU 1
HEX_RIGHT:    EQU 4       ; HEX3..HEX0 (4 digits, HEX3 = most significant)
HEX_LEFT:     EQU 5       ; HEX5..HEX4 (2 digits, HEX5 = most significant)

PT_INTERVAL:  EQU 32      ; 0x20
PT_SPEED:     EQU 33      ; 0x21
PT_MAX:       EQU 34      ; 0x22
PT_CONTROL:   EQU 35      ; 0x23
PT_TIMER:     EQU 36      ; 0x24
PT_COUNT:     EQU 37      ; 0x25

; ============================================================================
; CONTROL BITS (immediate operands)
; ============================================================================
WRAP_BIT:     EQU 64      ; control bit 6: wrap at the end interval
CMD_REVERSE:  EQU 32      ; control bit 5
CMD_PAUSE:    EQU 4       ; control bit 2
CMD_START:    EQU 67      ; wrap | up | restart  (64 + 2 + 1)
