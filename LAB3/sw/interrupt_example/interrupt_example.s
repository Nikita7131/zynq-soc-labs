/* interrupt_example.s - the "Interrupt Example": interrupts from the A9
   private timer and from the pushbutton KEYs through the GIC.
   - The timer interrupts every 0.1 s; its ISR rotates a pattern on HEX3..HEX0
     and moves a lit LED, in the current direction.
   - KEY0 reverses the direction; KEY1 loads the pattern from the switches.
   The main program only sets things up and then waits in a loop doing nothing:
   all the work is done in the interrupt service routines (isr.s). */
        .include    "address_map_arm.s"

        .equ    TIMER_LOAD, PRIV_TIMER_HZ / 10 - 1      /* 0.1 s */

        .text
        .global     _start
_start:
/* stack pointers for IRQ and SVC modes */
        MOV     R1, #INT_DISABLE | IRQ_MODE
        MSR     CPSR_c, R1
        LDR     SP, =__stack_irq
        MOV     R1, #INT_DISABLE | SVC_MODE
        MSR     CPSR_c, R1
        LDR     SP, =__stack_svc

/* exception vector table (exceptions.s) instead of the one at 0x0 */
        LDR     R0, =_vectors
        MCR     p15, 0, R0, c12, c0, 0  /* VBAR */

        BL      CONFIG_GIC              /* configure the ARM generic interrupt controller */

/* A9 private timer: 0.1 s, auto-reload, interrupt enabled */
        LDR     R0, =MPCORE_PRIV_TIMER
        LDR     R1, =TIMER_LOAD
        STR     R1, [R0]
        MOV     R1, #0b111              /* IRQ enable, auto-reload, enable */
        STR     R1, [R0, #8]

/* KEYs: interrupt on a press of KEY0 or KEY1 */
        LDR     R0, =KEY_BASE
        MOV     R1, #0x3
        STR     R1, [R0, #0xC]          /* clear old edges */
        STR     R1, [R0, #0x8]          /* interruptmask */

/* enable IRQ interrupts in the processor */
        MOV     R1, #0b01000000 | SVC_MODE   /* I = 0 (IRQ on), F = 1 */
        MSR     CPSR_c, R1

IDLE:   B       IDLE                    /* main program simply idles */

/* Configure the GIC: the private timer (ID 29) and the KEYs (ID 61) go to CPU0 */
CONFIG_GIC:
        PUSH    {LR}
        MOV     R0, #MPCORE_PRIV_TIMER_IRQ
        MOV     R1, #1
        BL      CONFIG_INTERRUPT
        MOV     R0, #KEYS_IRQ
        MOV     R1, #1
        BL      CONFIG_INTERRUPT

        LDR     R0, =MPCORE_GIC_CPUIF
        LDR     R1, =0xFFFF             /* priority mask: allow all priorities */
        STR     R1, [R0, #ICCPMR]
        MOV     R1, #1
        STR     R1, [R0, #ICCICR]       /* enable the CPU interface */
        LDR     R0, =MPCORE_GIC_DIST
        STR     R1, [R0, #ICDDCR]       /* enable the distributor */
        POP     {PC}

/* R0 = interrupt ID, R1 = CPU target mask:
   set the enable bit in ICDISERn and the target byte in ICDIPTRn */
CONFIG_INTERRUPT:
        LDR     R2, =MPCORE_GIC_DIST
        LSR     R3, R0, #5              /* register n = ID / 32 */
        ADD     R3, R2, R3, LSL #2
        ADD     R3, R3, #ICDISER
        AND     R4, R0, #0x1F           /* bit = ID % 32 */
        MOV     R5, #1
        LSL     R5, R5, R4
        LDR     R4, [R3]
        ORR     R4, R4, R5
        STR     R4, [R3]

        ADD     R3, R2, #ICDIPTR        /* one target byte per ID */
        STRB    R1, [R3, R0]
        BX      LR
        .end
