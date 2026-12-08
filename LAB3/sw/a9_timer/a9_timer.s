/* a9_timer.s - the "ARM A9 Timer Example": uses the A9 private timer of the
   MPCore (polling, no interrupts).
   The timer is loaded for 10 ms periods in auto-reload mode. The program waits
   for the timer's event flag, clears it and counts hundredths of a second:
     HEX3..HEX0  - stopwatch SS.hh (seconds and hundredths, wraps at 60 s)
     LEDR        - seconds in binary
   The HEX registers take raw segments, so digits go through the SEG7 table. */
        .include    "address_map_arm.s"

        .equ    TICK_LOAD, PRIV_TIMER_HZ / 100 - 1     /* 10 ms */

        .text
        .global     _start
_start:
        LDR     R0, =MPCORE_PRIV_TIMER
        LDR     R1, =TICK_LOAD
        STR     R1, [R0]                /* load register */
        MOV     R1, #0b011              /* auto-reload = 1, enable = 1, no IRQ */
        STR     R1, [R0, #8]            /* control register */

        LDR     R2, =HEX3_HEX0_BASE
        LDR     R3, =LEDR_BASE
        LDR     R4, =SEG7
        MOV     R5, #0                  /* hundredths 0..99 */
        MOV     R6, #0                  /* seconds 0..59 */

WAIT:   LDR     R1, [R0, #0xC]          /* status: event flag set at every reload */
        CMP     R1, #0
        BEQ     WAIT
        STR     R1, [R0, #0xC]          /* write 1 to clear the flag */

        ADD     R5, R5, #1              /* count hundredths and seconds */
        CMP     R5, #100
        BLT     SHOW
        MOV     R5, #0
        ADD     R6, R6, #1
        CMP     R6, #60
        MOVGE   R6, #0

SHOW:   STR     R6, [R3]                /* seconds on the LEDs */
        MOV     R0, R6
        BL      TWO_DIGITS              /* R7 = segments of the seconds */
        MOV     R8, R7, LSL #16         /* HEX3 HEX2 */
        MOV     R0, R5
        BL      TWO_DIGITS
        ORR     R8, R8, R7              /* HEX1 HEX0 */
        STR     R8, [R2]
        LDR     R0, =MPCORE_PRIV_TIMER
        B       WAIT

/* R0 = 0..99 -> R7 = (segments of tens << 8) | segments of ones */
TWO_DIGITS:
        MOV     R9, #0                  /* tens: subtract 10 (no divide instruction) */
TENS:   CMP     R0, #10
        SUBGE   R0, R0, #10
        ADDGE   R9, R9, #1
        BGE     TENS
        LDRB    R7, [R4, R9]
        LDRB    R10, [R4, R0]
        ORR     R7, R10, R7, LSL #8
        BX      LR

/* bit k = segment k (a..g), 1 = on - the DE1-SoC HEX register format */
SEG7:   .byte   0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07, 0x7F, 0x6F
        .end
