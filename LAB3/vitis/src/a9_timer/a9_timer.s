/* a9_timer.s - the "ARM A9 Timer Example": uses the A9 private timer of the
   MPCore (polling, no interrupts).
   The timer is loaded for 10 ms periods in auto-reload mode. The program waits
   for the timer's event flag, clears it and counts hundredths of a second:
     HEX3..HEX0  - stopwatch SS.hh (seconds and hundredths, wraps at 60 s)
     LEDR        - seconds in binary
   The HEX registers take raw segments, so digits go through the SEG7 table. */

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
