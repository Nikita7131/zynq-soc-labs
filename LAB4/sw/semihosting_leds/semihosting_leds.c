#include <stdio.h>
#include <time.h>
#include "address_map_arm.h"

/* Individual task: the semihosting example, and the answer to "What is your age?"
 * is shown on LEDR[7:0] and, in decimal, on HEX1-HEX0. */

/* bit k = segment k (a..g), 1 = on - the DE1-SoC HEX format */
static const unsigned char seg7[10] = {0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07, 0x7F, 0x6F};

int main(void){

    char str[64];
    int age = 0;
    volatile int * led_ptr = (int *)LEDR_BASE;
    volatile int * hex_ptr = (int *)HEX3_HEX0_BASE;

    // Get the initial timestamp
    clock_t start_time = clock();

    // Printf, scanf, and some time functions
    while(1){
        printf("What is your name?\n");
        scanf("%s",str);
        printf("What is your age?\n");
        scanf("%d",&age);

        *led_ptr = age;                                     /* LEDR[7:0] */
        *hex_ptr = (seg7[(age / 10) % 10] << 8) | seg7[age % 10];   /* HEX1-HEX0 */

        printf("%s, you are %d years old.\n",str,age);
        printf("It's been %d seconds since we started\n",(int)(clock()-start_time)/CLOCKS_PER_SEC);
        printf("It's been %d seconds since 1970 Jan 1\n",(int)time(NULL));
    }

    return 0;
}
