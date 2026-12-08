/* getting_started.s - the "Getting Started" sample for the ARM Cortex-A9:
   uses the parallel ports of the Computer.
   1. Displays a rotating pattern on the HEX displays (HEX3..HEX0 here) and on
      the red LEDs.
   2. If a KEY is pressed, the pattern is taken from the switches (butt1..butt8,
      the byte repeated four times); the program waits until the KEY is released.
   The rotation speed is set by a software delay loop. */
        .include    "address_map_arm.s"

        .equ    DELAY_COUNT, 133000000      /* ~0.2 s between rotations: the loop takes ~1 cycle of 666.7 MHz (measured) */

        .text
        .global     _start
_start:
        LDR     R0, =HEX3_HEX0_BASE     /* HEX3..HEX0, one byte (7 segments) per digit */
        LDR     R1, =LEDR_BASE
        LDR     R2, =SW_BASE
        LDR     R3, =KEY_BASE
        LDR     R4, =0x0F0F0F0F         /* initial pattern */

DISPLAY:
        STR     R4, [R0]                /* pattern on the HEX displays */
        STR     R4, [R1]                /* low 8 bits on the LEDs */

        LDR     R5, [R3]                /* any KEY pressed? */
        CMP     R5, #0
        BEQ     NO_KEY
        LDR     R4, [R2]                /* new pattern from the switches */
        AND     R4, R4, #0xFF
        ORR     R4, R4, R4, LSL #8      /* repeat the byte in all four digits */
        ORR     R4, R4, R4, LSL #16
WAIT:   LDR     R5, [R3]                /* wait for the KEY to be released */
        CMP     R5, #0
        BNE     WAIT

NO_KEY:
        LDR     R6, =DELAY_COUNT
DELAY:  SUBS    R6, R6, #1
        BNE     DELAY

        ROR     R4, R4, #1              /* rotate the pattern right by one bit */
        B       DISPLAY
        .end
