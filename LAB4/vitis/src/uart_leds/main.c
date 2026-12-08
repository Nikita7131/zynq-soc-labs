#include <stdio.h>
#include "xiltimer.h"         /* XTime_GetTime: 64-bit counter of the A9 global timer */
#include "xil_io.h"
#include "xuartps_hw.h"        /* PS UART0 = stdin/stdout */

#define GLOBAL_TIMER_CONTROL 0xF8F00208     /* A9 MPCore global timer, control register */
#define GLOBAL_TIMER_HZ      333333333      /* CPU clock / 2 (CPU 666.667 MHz) */

/* Memory map of Computer_System (Lab 4) */
#define LEDR_BASE         0x41200000
#define HEX3_HEX0_BASE    0x41210000

/* Individual task: the example program (terminal = PS UART0), and the answer to "What is your age?"
 * is shown on LEDR[7:0] and, in decimal, on HEX1-HEX0. */

/* bit k = segment k (a..g), 1 = on - the DE1-SoC HEX format */
static const unsigned char seg7[10] = {0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07, 0x7F, 0x6F};

int main(void){

    char str[64];
    int age = 0;
    volatile int * led_ptr = (int *)LEDR_BASE;
    volatile int * hex_ptr = (int *)HEX3_HEX0_BASE;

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

        *led_ptr = age;                                     /* LEDR[7:0] */
        *hex_ptr = (seg7[(age / 10) % 10] << 8) | seg7[age % 10];   /* HEX1-HEX0 */

        printf("%s, you are %d years old.\n",str,age);
        XTime_GetTime(&now);
        printf("It's been %d seconds since we started\n",(int)((now-start_time)/GLOBAL_TIMER_HZ));
    }

    return 0;
}
