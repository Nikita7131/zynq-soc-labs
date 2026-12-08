/* simple_program.s (Lab 4): copies the switches to the red LEDs, as in Lab 3,
   and in addition shows the number on the LEDs in decimal on HEX2..HEX0. */

/* Memory map of Computer_System (Lab 4) - the counterpart of address_map_arm.s.
   Lightweight HPS-to-FPGA bridge (LWH2F) = M_AXI_GP0, HPS-to-FPGA (H2F) = M_AXI_GP1.
   The FPGA ports are AXI GPIO: data register at offset 0 (SysID: ID at 0, time at 8). */
        .equ    LEDR_BASE,           0x41200000     /* LEDs, 8 bits */
        .equ    HEX3_HEX0_BASE,      0x41210000     /* raw segments, one byte per digit */
        .equ    SW_BASE,             0x41220000     /* Slider_Switches = butt8..butt1 */
        .equ    SYSID_BASE,          0x41230000     /* 0x4C414234 "LAB4"; +8 build time */
        .equ    ONCHIP_SRAM_BASE,    0x80000000     /* 256 KB on H2F */
        .equ    DDR_BASE,            0x00000000
        .equ    DDR_END,             0x1FFFFFFF
        .equ    MPCORE_PRIV_TIMER,   0xF8F00600
        .text
        .global     _start
_start:
        LDR     R1, =LEDR_BASE          /* Address of red LEDs. */
        LDR     R2, =SW_BASE            /* Address of switches. */
        LDR     R4, =HEX3_HEX0_BASE     /* Address of the HEX displays. */
        LDR     R5, =SEG7               /* digit -> segments table */
LOOP:
        LDR     R3, [R2]                /* Read the state of switches. */
        STR     R3, [R1]                /* Display the state on LEDs. */

        MOV     R0, R3                  /* R0 = 0..255 -> hundreds, tens, ones */
        MOV     R6, #0
HUND:   CMP     R0, #100
        SUBGE   R0, R0, #100
        ADDGE   R6, R6, #1
        BGE     HUND
        MOV     R7, #0
TENS:   CMP     R0, #10
        SUBGE   R0, R0, #10
        ADDGE   R7, R7, #1
        BGE     TENS
        LDRB    R8, [R5, R0]            /* HEX0 = ones */
        LDRB    R9, [R5, R7]            /* HEX1 = tens */
        ORR     R8, R8, R9, LSL #8
        LDRB    R9, [R5, R6]            /* HEX2 = hundreds */
        ORR     R8, R8, R9, LSL #16
        STR     R8, [R4]                /* HEX3 stays dark */
        B       LOOP

/* bit k = segment k (a..g), 1 = on */
SEG7:   .byte   0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07, 0x7F, 0x6F
        .end
