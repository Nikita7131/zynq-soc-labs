/* interrupt_example.s - the "Interrupt Example": interrupts from the A9
   private timer and from the pushbutton KEYs through the GIC.
   - The timer interrupts every 0.1 s; its ISR rotates a pattern on HEX3..HEX0
     and moves a lit LED, in the current direction.
   - KEY0 reverses the direction; KEY1 loads the pattern from the switches.
   The main program only sets things up and then waits in a loop doing nothing:
   all the work is done in the interrupt service routines (below). */

/* Memory map of the "Smart ZYNQ SP Computer" - the counterpart of
   address_map_arm.s of the DE1-SoC Computer (only the addresses differ).

   DE1-SoC Computer                      Smart ZYNQ SP Computer
   DDR      0x00000000 .. 0x3FFFFFFF      0x00000000 .. 0x1FFFFFFF (512 MB)
   LEDR     0xFF200000                    0x43C00000 (+ same offsets below)
   HEX3_0   0xFF200020                    0x43C00020
   HEX5_4   0xFF200030                    0x43C00030
   SW       0xFF200040                    0x43C00040
   KEY      0xFF200050                    0x43C00050
   A9 private timer 0xFFFEC600            0xF8F00600
   GIC CPU interface 0xFFFEC100           0xF8F00100
   GIC distributor  0xFFFED000            0xF8F01000
   KEY interrupt ID 73                    61 (IRQ_F2P[0])
   private timer ID 29                    29 (the same Cortex-A9 MPCore) */

        .equ    DDR_BASE,            0x00000000
        .equ    DDR_END,             0x1FFFFFFF

/* parallel ports in the FPGA (de1_io_axi on M_AXI_GP0) */
        .equ    LEDR_BASE,           0x43C00000
        .equ    HEX3_HEX0_BASE,      0x43C00020
        .equ    HEX5_HEX4_BASE,      0x43C00030
        .equ    SW_BASE,             0x43C00040
        .equ    KEY_BASE,            0x43C00050     /* +8 interruptmask, +0xC edgecapture */

/* Cortex-A9 MPCore private peripherals */
        .equ    MPCORE_PRIV_TIMER,   0xF8F00600     /* load, counter, control, status */
        .equ    MPCORE_GIC_CPUIF,    0xF8F00100
        .equ    MPCORE_GIC_DIST,     0xF8F01000

/* private timer clock = CPU clock / 2 (ps7_init: CPU 666.667 MHz) */
        .equ    PRIV_TIMER_HZ,       333333333

/* GIC interrupt IDs */
        .equ    MPCORE_PRIV_TIMER_IRQ, 29
        .equ    KEYS_IRQ,            61

/* GIC CPU interface registers */
        .equ    ICCICR,              0x00
        .equ    ICCPMR,              0x04
        .equ    ICCIAR,              0x0C
        .equ    ICCEOIR,             0x10
/* GIC distributor registers */
        .equ    ICDDCR,              0x000
        .equ    ICDISER,             0x100
        .equ    ICDIPR,              0x400
        .equ    ICDIPTR,             0x800

/* CPSR mode bits, with IRQ and FIQ masked */
        .equ    INT_DISABLE,         0b11000000
        .equ    IRQ_MODE,            0b10010
        .equ    SVC_MODE,            0b10011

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

/* exception vector table (below) instead of the one at 0x0 */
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

/* ---- exception vector table and the IRQ handler ---- */
        .section    .vectors, "ax"
        .global     _vectors
_vectors:
        B       _start                  /* reset */
        B       SERVICE_UND             /* undefined instruction */
        B       SERVICE_SVC             /* software interrupt */
        B       SERVICE_ABT_INST        /* prefetch abort */
        B       SERVICE_ABT_DATA        /* data abort */
        .word   0                       /* unused */
        B       SERVICE_IRQ             /* IRQ interrupt */
        B       SERVICE_FIQ             /* FIQ interrupt */

        .text
SERVICE_IRQ:
        PUSH    {R0-R7, LR}
        LDR     R4, =MPCORE_GIC_CPUIF
        LDR     R5, [R4, #ICCIAR]       /* read the interrupt ID */

        CMP     R5, #MPCORE_PRIV_TIMER_IRQ
        BNE     NOT_TIMER
        BL      PRIV_TIMER_ISR
        B       EXIT_IRQ
NOT_TIMER:
        CMP     R5, #KEYS_IRQ
        BNE     EXIT_IRQ                /* spurious (1023) or unexpected */
        BL      KEY_ISR

EXIT_IRQ:
        STR     R5, [R4, #ICCEOIR]      /* end of interrupt */
        POP     {R0-R7, LR}
        SUBS    PC, LR, #4              /* return and restore CPSR */

/* the other exceptions are not used: stop here */
SERVICE_UND:        B   SERVICE_UND
SERVICE_SVC:        B   SERVICE_SVC
SERVICE_ABT_INST:   B   SERVICE_ABT_INST
SERVICE_ABT_DATA:   B   SERVICE_ABT_DATA
SERVICE_FIQ:        B   SERVICE_FIQ

/* ---- interrupt service routines ---- */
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
