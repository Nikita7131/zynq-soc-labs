/* Smart ZYNQ SP "virtual DE1-SoC" address map.
 * Same register offsets as the DE1-SoC Computer lightweight bridge; only the
 * base moves from 0xFF200000 (DE1-SoC) to the Zynq M_AXI_GP0 window. */
#ifndef ADDRESS_MAP_ZYNQ_H
#define ADDRESS_MAP_ZYNQ_H

#define LW_BRIDGE_BASE   0x43C00000   /* DE1-SoC: 0xFF200000 */
#define LW_BRIDGE_SPAN   0x00010000

#define LEDR_BASE        0x00000000   /* LEDR9..0                        */
#define HEX3_HEX0_BASE   0x00000020   /* HEX3..0, 8 bits each, [6:0] used */
#define HEX5_HEX4_BASE   0x00000030   /* HEX5..4                         */
#define SW_BASE          0x00000040   /* SW7..0 = butt8..butt1           */
#define KEY_BASE         0x00000050   /* KEY1..0 data (J20, K21), 1 = pressed */
#define ID_BASE          0x00000070   /* reads 0xDE10C0DE                */
#define KEY_ALL          0x3          /* KEY0, KEY1                      */
#define TIMER0_BASE      0x00002000   /* FPGA Timer0 (interval timer), DE1-SoC: 0xFF202000 */
#define TIMER0_SPAN      0x00000020
/* interval timer registers, word offsets from TIMER0_BASE */
#define TIMER_STATUS        0           /* bit0 TO (write: clear), bit1 RUN    */
#define TIMER_CONTROL       1           /* bit0 ITO, bit1 CONT, bit2 START, bit3 STOP */
#define TIMER_PERIODL       2
#define TIMER_PERIODH       3
#define TIMER_SNAPL         4
#define TIMER_SNAPH         5
#define TIMER_ITO           0x1
#define TIMER_CONT          0x2
#define TIMER_START         0x4
#define TIMER_STOP          0x8
#define TIMER_CLOCK_HZ      100000000   /* the timer counts at 100 MHz */

/* KEY PIO registers, word offsets from KEY_BASE (same as Altera PIO) */
#define KEYPIO_DATA         0
#define KEYPIO_INTMASK      2
#define KEYPIO_EDGECAPTURE  3

#endif
