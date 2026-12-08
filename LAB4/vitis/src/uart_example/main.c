#include <stdio.h>
#include "xiltimer.h"         /* XTime_GetTime: 64-bit counter of the A9 global timer */
#include "xil_io.h"
#include "xuartps_hw.h"        /* PS UART0 = stdin/stdout */

#define GLOBAL_TIMER_CONTROL 0xF8F00208     /* A9 MPCore global timer, control register */
#define GLOBAL_TIMER_HZ      333333333      /* CPU clock / 2 (CPU 666.667 MHz) */

/* This program demonstrates use of functions in C Standard Library on the Arm A9.
 * The terminal of the host computer is the UART of the board (PS UART0, 115200 8N1).
 * It performs the following:
 *  1. prints characters to the terminal of the host computer
 *  2. reads characters from host computer to target system
 */
int main(void){

    char str[64];
    int age = 0;

    // Get the initial timestamp (the board has no real-time clock, so the
    // time is counted by the global timer of the Cortex-A9 MPCore)
    XTime start_time, now;
    Xil_Out32(GLOBAL_TIMER_CONTROL, 1);     /* start the global timer */
    XTime_GetTime(&start_time);

    // Skip the bytes the UART received before the program started
    while (XUartPs_IsReceiveData(STDIN_BASEADDRESS))
        (void)XUartPs_ReadReg(STDIN_BASEADDRESS, XUARTPS_FIFO_OFFSET);

    // Printf, scanf, and some time functions
    while(1){
        printf("What is your name?\n");
        scanf("%63s",str);         // at most 63 characters: str has 64 bytes
        printf("What is your age?\n");
        scanf("%d",&age);

        printf("%s, you are %d years old.\n",str,age);
        XTime_GetTime(&now);
        printf("It's been %d seconds since we started\n",(int)((now-start_time)/GLOBAL_TIMER_HZ));
    }

    return 0;
}
