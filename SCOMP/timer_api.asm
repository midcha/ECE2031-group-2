; ECE 2031 timer API

InitTimer:
    LOADI 0
    STORE TimerPauseMask
    CALL SetInterval
    CALL SetSpeed
    CALL SetMax
    CALL ResetTimer
    RETURN

SetInterval:
    LOAD ConfigInterval
    OUT TIMER_INTERVAL
    RETURN

SetSpeed:
    LOAD ConfigSpeed
    OUT TIMER_SPEED
    RETURN

SetMax:
    LOAD ConfigMax
    OUT TIMER_MAX
    RETURN

PauseTimer:
    LOADI TIMER_CTRL_PAUSE
    JUMP TimerSetPause

ResumeTimer:
    LOADI 0
TimerSetPause:
    STORE TimerPauseMask
    ADD TimerWrapMask
    OUT TIMER_CONTROL
    RETURN

ReverseTimer:
    LOAD TimerPauseMask
    ADD TimerWrapMask
    ADDI TIMER_CTRL_REVERSE
    OUT TIMER_CONTROL
    RETURN

ResetTimer:
    LOADI 0
    STORE TimerLastCount
    STORE CompletedIntervals
    STORE EventOccurred

    LOAD ConfigWrap
    JZERO TimerSaveWrap
    LOADI TIMER_CTRL_WRAP
TimerSaveWrap:
    STORE TimerWrapMask

    LOAD StartDirection
    JZERO TimerRestartDown
    LOADI TIMER_RESTART_UP
    JUMP TimerWriteRestart
TimerRestartDown:
    LOADI TIMER_RESTART_DOWN
TimerWriteRestart:
    ADD TimerPauseMask
    ADD TimerWrapMask
    OUT TIMER_CONTROL
    RETURN

IncreaseSpeed:
    LOAD ConfigSpeed
    SUB MaxSpeed
    JNEG TimerIncreaseSpeed
    RETURN
TimerIncreaseSpeed:
    LOAD ConfigSpeed
    ADDI 1
    STORE ConfigSpeed
    OUT TIMER_SPEED
    RETURN

DecreaseSpeed:
    LOAD ConfigSpeed
    SUB SpeedDrop
    SUB MinSpeed
    JNEG TimerClampSpeed
    LOAD ConfigSpeed
    SUB SpeedDrop
    STORE ConfigSpeed
    OUT TIMER_SPEED
    RETURN
TimerClampSpeed:
    LOAD MinSpeed
    STORE ConfigSpeed
    OUT TIMER_SPEED
    RETURN

ReadTimer:
    IN TIMER_POSITION
    STORE CurrentTimer
    RETURN

ReadCount:
    IN TIMER_COUNT
    STORE CompletedIntervals
    RETURN

PollTimerEvent:
    IN TIMER_COUNT
    STORE CompletedIntervals
    SUB TimerLastCount
    JZERO TimerNoEvent

    LOAD CompletedIntervals
    STORE TimerLastCount
    LOADI 1
    STORE EventOccurred
    RETURN
TimerNoEvent:
    LOADI 0
    STORE EventOccurred
    RETURN

; Caller configuration
ConfigInterval:     DW 100
ConfigSpeed:        DW 40
ConfigMax:          DW 0     ; zero means unlimited intervals
StartDirection:     DW 1     ; zero starts down from INTERVAL, nonzero starts up from 0
ConfigWrap:         DW 0     ; zero oscillates, nonzero wraps

MinSpeed:           DW 1
MaxSpeed:           DW 60
SpeedDrop:          DW 4

; Read results
CurrentTimer:       DW 0
CompletedIntervals: DW 0
EventOccurred:      DW 0

; Timer state
TimerPauseMask:     DW 0
TimerWrapMask:      DW 0
TimerLastCount:     DW 0

; Matches the VHDL base address of 0x20
TIMER_INTERVAL:     EQU 32
TIMER_SPEED:        EQU 33
TIMER_MAX:          EQU 34
TIMER_CONTROL:      EQU 35
TIMER_POSITION:     EQU 36
TIMER_COUNT:        EQU 37

TIMER_RESTART_DOWN: EQU 1
TIMER_RESTART_UP:   EQU 3
TIMER_CTRL_PAUSE:   EQU 4
TIMER_CTRL_REVERSE: EQU 32
TIMER_CTRL_WRAP:    EQU 64
