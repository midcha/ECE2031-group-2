; Display the timer position and interval count using timer_api.asm.
ORG 0

Start:
    CALL InitTimer

DebugLoop:
    CALL ReadTimer
    OUT HEX_RIGHT

    CALL PollTimerEvent
    LOAD CompletedIntervals
    OUT HEX_LEFT
    JUMP DebugLoop

HEX_RIGHT: EQU 4
HEX_LEFT:  EQU 5
