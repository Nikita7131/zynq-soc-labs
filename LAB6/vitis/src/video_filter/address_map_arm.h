/* This file provides address values that exist in the system (Lab 6, Smart ZYNQ SP).
 * DE1-SoC: parallel ports at 0xFF200000, Video-In 0xFF203060, edge detection 0xFF203070.
 * Here: parallel ports de1_io_axi at 0x43C00000, video_sys at 0x43C80000 with the same
 * register offsets; the camera frames come from the PC over USB (video_link.h). */

#define BOARD                 "Smart ZYNQ SP"

/* Memory */
#define DDR_BASE              0x00000000
#define DDR_END               0x1FFFFFFF
#define FPGA_PIXEL_BUF_BASE   0x43CC0000      /* 320 x 240, RGB565, 2 pixels per word */
#define FPGA_PIXEL_BUF_END    0x43CDFFFF

/* FPGA devices */
#define LED_BASE              0x43C00000
#define LEDR_BASE             0x43C00000
#define HEX3_HEX0_BASE        0x43C00020
#define SW_BASE               0x43C00040
#define KEY_BASE              0x43C00050
#define HDMI_CTRL_BASE        0x43C80030      /* bit0 gray, bit1 negative */
#define VIDEO_IN_BASE         0x43C80060
#define EDGE_DETECT_CTRL_BASE 0x43C80070      /* +0 on/off, +4 threshold [7:0], gain [11:8] */
