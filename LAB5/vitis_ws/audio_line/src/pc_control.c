/* pc_control.c - commands from the PC over UART0 (stdin/stdout of the BSP) */
#include "xparameters.h"
#include "xuartps_hw.h"
#include "xil_printf.h"
#include "pc_control.h"

void pc_control_init(void)
{
	/* UART0 goes through EMIO: until the PS-PL link is opened the RX line reads 0,
	 * so the FIFO may hold zero bytes received before the program started */
	while (XUartPs_IsReceiveData(STDIN_BASEADDRESS))
		(void)XUartPs_ReadReg(STDIN_BASEADDRESS, XUARTPS_FIFO_OFFSET);
}

int pc_key(void)
{
	int c;

	if (!XUartPs_IsReceiveData(STDIN_BASEADDRESS))
		return 0;
	c = XUartPs_ReadReg(STDIN_BASEADDRESS, XUARTPS_FIFO_OFFSET) & 0xFF;
	return c;
}

void pc_report(const char *state)
{
	xil_printf("%s\r\n", state);
}
