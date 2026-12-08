; Stop the Timer, ECE 2031 Group 2
; See README.md for the game controls and timer register map.

ORG 0

START:
    CALL INIT_GAME

MAIN_LOOP:
    LOAD STATE
    JZERO ST_SETUP ; 0 (setup)
    SUB ONE
    JZERO ST_REVEAL ; 1 (reveal)
    SUB ONE
    JZERO ST_COUNTDOWN ; 2 (countdown)
    SUB ONE
    JZERO ST_PLAY ; 3 (play)
    JUMP ST_OVER ; 4 (game over)

ST_SETUP:
    CALL APPLY_DIFFICULTY; reads SW9 to SW6 and pushes speed & target into timer

    ; Shows the speed in hex
    LOAD SPEED
    OUT HEX_RIGHT; shows sped in HEX3 to HEX0
SETUP_SHOWN:
    LOADI 0
    OUT HEX_LEFT
    LOADI 0
    OUT LEDS ; switches all leds off

    IN SW
    STORE SWITCHES
    LOAD SWITCHES
    AND SW0_BIT
    STORE CUR_SW0 
    JZERO SETUP_PREV ; checks if sw0 is currently low
    LOAD PREV_SW0
    JPOS SETUP_PREV ; checks if it's already 1
    LOADI 1
    STORE STATE
SETUP_PREV:
    LOAD CUR_SW0 ; updates prev_sw0
    STORE PREV_SW0
    JUMP MAIN_LOOP

ST_REVEAL:
    ; Keeps target and starting speed tied to the switches during the preview
    CALL APPLY_DIFFICULTY
    CALL SHOW_TARGET ; Draws target window on hex display
    CALL SHOW_TARGET_LEDS ; Draws target window on LEDS
REVEAL_READSW:
    IN SW
    STORE SWITCHES
    LOAD SWITCHES
    AND SW0_BIT
    STORE CUR_SW0
    JNZ REVEAL_PREV
    LOAD PREV_SW0
    JZERO REVEAL_PREV ; Starts countodwn
    LOADI 3
    STORE COUNTDOWN ; sets countdown to 3
    LOADI 2
    STORE STATE
REVEAL_PREV:
    LOAD CUR_SW0
    STORE PREV_SW0
    JUMP MAIN_LOOP

ST_COUNTDOWN:
    CALL SHOW_COUNTDOWN
    CALL DELAY
    LOAD COUNTDOWN
    ADDI -1
    STORE COUNTDOWN
    JNZ COUNTDOWN_LOOP ; counts down until 0

    LOADI 0 ; starts timer
    STORE PAUSE_MASK
    LOADI CMD_START
    OUT PT_CONTROL

    LOADI 0 ; resets score
    STORE SCORE
    IN PT_COUNT
    STORE PREV_COUNT

    ; Records switch levels before play so a switch held up doesn't count as a new press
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

ST_PLAY:
    IN PT_TIMER
    STORE CUR_TIMER ; current timer pos
    IN PT_COUNT
    STORE CUR_COUNT ; timer interval counter
    SUB PREV_COUNT
    JZERO PLAY_NO_PEN ; determines whether to add penalty (new interval withour reversal)
    ; Adds one penalty when the upward wrap count changes
    LOAD SCORE
    ADDI PENALTY
    STORE SCORE
    LOAD CUR_COUNT
    STORE PREV_COUNT
PLAY_NO_PEN:
    IN SW
    STORE SWITCHES

    ; SW1 toggles pause
    LOAD SWITCHES
    AND SW1_BIT
    STORE CUR_SW1
    JZERO PLAY_SW1_PREV
    LOAD PREV_SW1
    JPOS PLAY_SW1_PREV ; checks if already high (otherwise doesn't toggle)
    CALL TOGGLE_PAUSE
PLAY_SW1_PREV:
    LOAD CUR_SW1
    STORE PREV_SW1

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

ST_OVER:
    CALL SHOW_SCORE4
    LOADI 0
    OUT HEX_LEFT
    CALL BLINK_LEDS
    JUMP MAIN_LOOP

HANDLE_FLIP:
    LOAD SCORE
    ADDI 1
    STORE SCORE ; every flip increments count

    ; Both ends of the target window count as a hit
    LOAD CUR_TIMER
    SUB TARGET_LOW
    JNEG FLIP_OUT ; cur_timer < target_low
    LOAD TARGET_HIGH
    SUB CUR_TIMER
    JNEG FLIP_OUT ; target_high < cur_timer

	; Game won
    LOADI 4
    STORE STATE
    CALL DEBOUNCE
    RETURN

FLIP_OUT:
    ; Keeps the current pause setting and wrap mode when sending reverse
    LOAD PAUSE_MASK
    ADDI CMD_REVERSE ; reverse bit
    ADDI WRAP_BIT
    OUT PT_CONTROL
    CALL DEBOUNCE
    RETURN

TOGGLE_PAUSE:
    LOAD PAUSE_MASK
    JZERO PAUSE_ON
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

; Updates the timer registers on each setup
APPLY_DIFFICULTY:
    CALL READ_DIFFICULTY
    LOAD END_INTERVAL
    OUT PT_INTERVAL
    LOADI 0
    OUT PT_MAX
    LOAD SPEED
    OUT PT_SPEED
    RETURN

; The highest active switch in SW9..SW6 wins
; With all four off -> the last speed and target are kept
READ_DIFFICULTY:
    IN SW
    AND DIFF_MASK
    STORE DIFF_BITS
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

; Seven-segment displays

SHOW_TIMER:
    LOAD CUR_TIMER
    STORE BCDVAL ; val to convert
    CALL BIN_TO_BCD ; thousands / hundreds / tends / ones
    CALL PACK_BCD4 ; packs digits
    LOAD HEXWORD
    OUT HEX_RIGHT ; shows on displays
    RETURN

; During play there are two digits available for the score
SHOW_SCORE:
    LOAD SCORE
    STORE BCDVAL
    CALL BIN_TO_BCD ; same thing as show timer aobve (same process)
    CALL PACK_BCD2
    LOAD HEX2
    OUT HEX_LEFT
    RETURN

SHOW_SCORE4:
    LOAD SCORE
    STORE BCDVAL ; same thing as above
    CALL BIN_TO_BCD
    CALL PACK_BCD4
    LOAD HEXWORD
    OUT HEX_RIGHT
    RETURN

SHOW_TARGET:
    LOAD TARGET_LOW
    STORE BCDVAL
    CALL BIN_TO_BCD ; same thing as above

    ; Saves low bound's digits before converting the high bound
    LOAD HUND
    STORE LOWH
    LOAD TENS
    STORE LOWT
    LOAD ONES
    STORE LOWO

    LOAD TARGET_HIGH
    STORE BCDVAL
    CALL BIN_TO_BCD

    ; HEX5 HEX4 = low hundreds, low tens
    LOAD LOWH
    SHIFT 4
    OR LOWT
    OUT HEX_LEFT

    ; HEX3 HEX2 HEX1 HEX0 = low ones, high hundreds, high tens, high ones
    LOAD LOWO
    SHIFT 12; place at HEX3
    STORE TMP
    LOAD HUND
    SHIFT 8; place at HEX2
    OR TMP
    STORE TMP
    LOAD TENS
    SHIFT 4; place at HEX1
    OR TMP
    STORE TMP
    LOAD ONES
    OR TMP; place at HEX0
    OUT HEX_RIGHT; show combined word
    RETURN

SHOW_COUNTDOWN:
    LOAD COUNTDOWN
    SHIFT 12 ; place in nibble 3
    STORE TMP
    LOAD COUNTDOWN
    SHIFT 8; place in nibble 2
    OR TMP
    STORE TMP
    LOAD COUNTDOWN
    SHIFT 4 ; place in nibble 1
    OR TMP
    STORE TMP
    LOAD COUNTDOWN
    OR TMP ; place in nibble 0
    OUT HEX_RIGHT ; all 4 nibbles

    LOAD COUNTDOWN
    SHIFT 4
    OR COUNTDOWN
    OUT HEX_LEFT

    ; Lights three LEDs for each count remaining
    LOAD COUNTDOWN
    SUB THREE ; count - 3
    JZERO CD_LED3
    LOAD COUNTDOWN
    SUB TWO ; count - 2
    JZERO CD_LED2
    LOADI 7
    OUT LEDS
    RETURN
CD_LED2:
    LOADI 63 ; 6 LEDs
    OUT LEDS
    RETURN
CD_LED3:
    LOADI 511  ; 9 LEDS
    OUT LEDS
    RETURN

SHOW_TIMER_LEDS:
    LOAD CUR_TIMER
    CALL DIV100_BAR ; AC/100
    LOAD BAR
    CALL MASK_FROM_BAR
    LOAD LED_MASK
    OUT LEDS
    RETURN

; The difference between the rounded bars shows the target window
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

; Extracts the decimal digits by subtracting each place value
BIN_TO_BCD:
    LOAD BCDVAL
    STORE REM
    LOADI 0
    STORE THOU ; thousands = 0
TH_LOOP:
    LOAD REM
    SUB C1000 ; remainder - 1000
    JNEG TH_DONE
    STORE REM
    LOAD THOU
    ADDI 1
    STORE THOU
    JUMP TH_LOOP
TH_DONE:
    LOADI 0
    STORE HUND
H_LOOP:
    LOAD REM
    SUB C100 ; remainder - 100
    JNEG H_DONE
    STORE REM
    LOAD HUND
    ADDI 1
    STORE HUND
    JUMP H_LOOP
H_DONE:
    LOADI 0
    STORE TENS
T_LOOP:
    LOAD REM
    SUB C10 ; remainder - 10
    JNEG T_DONE
    STORE REM
    LOAD TENS
    ADDI 1
    STORE TENS
    JUMP T_LOOP
T_DONE:
    LOAD REM
    STORE ONES
    RETURN

; The display port takes one digit per nibble
PACK_BCD4:
    LOAD THOU
    SHIFT 12 ; nibble 3 = thousnads
    STORE HEXWORD
    LOAD HUND
    SHIFT 8 ; nibble 2 = hundreds
    OR HEXWORD
    STORE HEXWORD
    LOAD TENS
    SHIFT 4 ; nibble 1 = tens
    OR HEXWORD
    STORE HEXWORD
    LOAD ONES
    OR HEXWORD ; nibble 0 = ones
    STORE HEXWORD
    RETURN

PACK_BCD2:
    LOAD TENS
    SHIFT 4
    OR ONES
    STORE HEX2
    RETURN

; One LED for each full 100 counts 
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

; Sets one low bit in LED_MASK for each count in AC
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

; Busy waits between countdown digits and LED flashes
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

; Short wait before sampling the switches again (to avoid issues)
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

; stores all vals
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
    STORE COUNTDOWN
    STORE BLINK_STATE
    STORE SPEED
    STORE TARGET_LOW
    STORE TARGET_HIGH

    ; Leaves the timer at speed zero initially
    LOAD END_INTERVAL
    OUT PT_INTERVAL
    LOADI 0
    OUT PT_MAX
    LOADI 0
    OUT PT_SPEED
    RETURN

; Game settings
END_INTERVAL:    DW 1000   ; upper wrap endpoint
PENALTY:         EQU 1     ; points per observed change in COUNT

SPD_EASY:        DW 8
SPD_MEDIUM:      DW 16
SPD_HARD:        DW 32
SPD_EXTREME:     DW 64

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

; Runtime state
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
COUNTDOWN:    DW 0
SPEED:        DW 0
TARGET_LOW:   DW 0
TARGET_HIGH:  DW 0
BLINK_STATE:  DW 0

BCDVAL:       DW 0
REM:          DW 0
THOU:         DW 0
HUND:         DW 0
TENS:         DW 0
ONES:         DW 0
HEXWORD:      DW 0
HEX2:         DW 0
LOWH:         DW 0
LOWT:         DW 0
LOWO:         DW 0
BAR:          DW 0
BAR_CNT:      DW 0
LED_MASK:     DW 0
LOW_MASK:     DW 0
DIV_TMP:      DW 0
TMP:          DW 0
D1:           DW 0
D2:           DW 0
D3:           DW 0

; I/O addresses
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

; Timer control masks
WRAP_BIT:     EQU 64      ; control bit 6: wrap at the end interval
CMD_REVERSE:  EQU 32      ; control bit 5
CMD_PAUSE:    EQU 4       ; control bit 2
CMD_START:    EQU 67      ; wrap | up | restart  (64 + 2 + 1)
