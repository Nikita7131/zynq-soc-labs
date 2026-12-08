/* isr.s - interrupt service routines of the Interrupt Example */
        .include    "address_map_arm.s"

        .global     PRIV_TIMER_ISR, KEY_ISR

        .text
/* A9 private timer: clear its event flag, rotate the HEX pattern and move the
   lit LED one step in the current direction */
PRIV_TIMER_ISR:
        LDR     R0, =MPCORE_PRIV_TIMER
        MOV     R1, #1
        STR     R1, [R0, #0xC]          /* clear the interrupt (event flag) */

        LDR     R0, =PATTERN
        LDR     R1, [R0]
        LDR     R2, =SHIFT_DIR
        LDR     R2, [R2]
        LDR     R3, =LED_POS
        LDR     R6, [R3]
        CMP     R2, #0
        BEQ     RIGHT
        ROR     R1, R1, #31             /* rotate left by one bit */
        LSL     R6, R6, #1              /* LED one step left, wrap LEDR7 -> LEDR0 */
        CMP     R6, #0x100
        MOVEQ   R6, #0x01
        B       STORE
RIGHT:  ROR     R1, R1, #1              /* rotate right by one bit */
        LSRS    R6, R6, #1              /* LED one step right, wrap LEDR0 -> LEDR7 */
        MOVEQ   R6, #0x80
STORE:  STR     R1, [R0]
        STR     R6, [R3]

        LDR     R0, =HEX3_HEX0_BASE
        STR     R1, [R0]
        LDR     R0, =LEDR_BASE
        STR     R6, [R0]
        BX      LR

/* KEYs: KEY0 reverses the direction, KEY1 loads the pattern from the switches */
KEY_ISR:
        LDR     R0, =KEY_BASE
        LDR     R1, [R0, #0xC]          /* edgecapture: which KEY was pressed */
        STR     R1, [R0, #0xC]          /* clear the interrupt */

        TST     R1, #0b01               /* KEY0 */
        LDRNE   R2, =SHIFT_DIR
        LDRNE   R3, [R2]
        EORNE   R3, R3, #1
        STRNE   R3, [R2]

        TST     R1, #0b10               /* KEY1 */
        BXEQ    LR
        LDR     R2, =SW_BASE
        LDR     R3, [R2]
        AND     R3, R3, #0xFF
        ORR     R3, R3, R3, LSL #8      /* the switch byte in all four digits */
        ORR     R3, R3, R3, LSL #16
        LDR     R2, =PATTERN
        STR     R3, [R2]
        BX      LR

        .data
        .global     PATTERN, SHIFT_DIR, LED_POS
PATTERN:    .word   0x0000000F          /* pattern shown on HEX3..HEX0 */
SHIFT_DIR:  .word   0                   /* 0 = right, 1 = left */
LED_POS:    .word   0x00000080          /* lit LED */
        .end
