/* This file provides address values that exist in the system (Lab 5, Smart ZYNQ SP).
 * DE1-SoC: the parallel ports are at 0xFF200000 (lightweight bridge), the audio port
 * at 0xFF203040. Here the parallel ports are de1_io_axi on M_AXI_GP0 (the same
 * register offsets), the audio port is the USB audio device of the PS (audio_port.h). */

#define BOARD                 "Smart ZYNQ SP"

/* Memory */
#define DDR_BASE              0x00000000
#define DDR_END               0x1FFFFFFF

/* FPGA devices (de1_io_axi) */
#define LED_BASE              0x43C00000
#define LEDR_BASE             0x43C00000
#define HEX3_HEX0_BASE        0x43C00020
#define SW_BASE               0x43C00040
#define KEY_BASE              0x43C00050
