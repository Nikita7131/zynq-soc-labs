/* Task 1: one red LED at a time runs LEDR0 -> LEDR9 and back, cyclically.
 * The delay uses nanosleep(). Ctrl+C turns the LEDs off and exits. */
#include <stdio.h>
#include <stdlib.h>
#include <signal.h>
#include <time.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/mman.h>
#include "address_map_zynq.h"

#define NUM_LEDS  10
#define DELAY_MS  100

static volatile sig_atomic_t stop;

static void on_sigint(int sig)
{
	(void)sig;
	stop = 1;
}

int main(int argc, char *argv[])
{
	struct timespec delay;
	volatile int *LEDR_ptr;
	void *LW_virtual;
	int fd, pos = 0, dir = 1;
	long ms = (argc > 1) ? strtol(argv[1], NULL, 0) : DELAY_MS;

	delay.tv_sec = ms / 1000;
	delay.tv_nsec = (ms % 1000) * 1000000L;

	if ((fd = open("/dev/mem", O_RDWR | O_SYNC)) == -1) {
		printf("ERROR: could not open \"/dev/mem\"...\n");
		return 1;
	}
	LW_virtual = mmap(NULL, LW_BRIDGE_SPAN, PROT_READ | PROT_WRITE, MAP_SHARED, fd, LW_BRIDGE_BASE);
	if (LW_virtual == MAP_FAILED) {
		printf("ERROR: mmap() failed...\n");
		close(fd);
		return 1;
	}
	LEDR_ptr = (int *)((char *)LW_virtual + LEDR_BASE);

	signal(SIGINT, on_sigint);
	signal(SIGTERM, on_sigint);
	printf("Running LED, %ld ms per step. Ctrl+C to stop.\n", ms);

	while (!stop) {
		*LEDR_ptr = 1 << pos;          /* exactly one LED on */
		nanosleep(&delay, NULL);
		if (pos == NUM_LEDS - 1)
			dir = -1;              /* reached LEDR9: go back to the right */
		else if (pos == 0)
			dir = 1;               /* reached LEDR0: go to the left */
		pos += dir;
	}

	*LEDR_ptr = 0;
	munmap(LW_virtual, LW_BRIDGE_SPAN);
	close(fd);
	return 0;
}
