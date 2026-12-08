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
