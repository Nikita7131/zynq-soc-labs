/* getting_started.s - the "Getting Started" sample for the ARM Cortex-A9:
   uses the parallel ports of the Computer.
   1. Displays a rotating pattern on the HEX displays (HEX3..HEX0 here) and on
      the red LEDs.
   2. If a KEY is pressed, the pattern is taken from the switches (butt1..butt8,
      the byte repeated four times); the program waits until the KEY is released.
   The rotation speed is set by a software delay loop. */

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
