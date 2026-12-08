/* Task 1: the message "Intel SoC FPGA" scrolls right to left over the seven-segment
 * displays HEX5..HEX0, like a running advertisement line. User space, /dev/mem.
 *   scroll [ms per step]      (default 300, Ctrl+C clears the displays and exits) */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <signal.h>
#include <time.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/mman.h>
#include "address_map_zynq.h"

#define NUM_HEX 6

static volatile sig_atomic_t stop;
static void on_signal(int sig) { (void)sig; stop = 1; }

/* segment patterns: bit 0 = a ... bit 6 = g */
static unsigned char seg7(char c)
{
	switch (c) {
	case 'I': return 0x06;   /* like 1        */
	case 'n': return 0x54;
	case 't': return 0x78;
	case 'e': return 0x7B;
	case 'l': return 0x30;
	case 'S': return 0x6D;
	case 'o': return 0x5C;
	case 'C': return 0x39;
	case 'F': return 0x71;
	case 'P': return 0x73;
	case 'G': return 0x3D;
	case 'A': return 0x77;
	default:  return 0x00;   /* space         */
	}
}

int main(int argc, char *argv[])
{
	const char *msg = "      Intel SoC FPGA      ";   /* blanks: enter and leave the display */
	long ms = (argc > 1) ? strtol(argv[1], NULL, 0) : 300;
	struct timespec delay = { ms / 1000, (ms % 1000) * 1000000L };
	volatile int *HEX3_HEX0_ptr, *HEX5_HEX4_ptr;
	void *LW_virtual;
	int fd, pos = 0, len = strlen(msg);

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
	HEX3_HEX0_ptr = (int *)((char *)LW_virtual + HEX3_HEX0_BASE);
	HEX5_HEX4_ptr = (int *)((char *)LW_virtual + HEX5_HEX4_BASE);

	signal(SIGINT, on_signal);
	signal(SIGTERM, on_signal);
	printf("Scrolling \"Intel SoC FPGA\", %ld ms per step. Ctrl+C to stop.\n", ms);

	while (!stop) {
		unsigned char d[NUM_HEX];      /* d[0] = HEX5 (left) ... d[5] = HEX0 (right) */
		int i;

		for (i = 0; i < NUM_HEX; i++)
			d[i] = seg7(msg[(pos + i) % len]);
		*HEX5_HEX4_ptr = d[0] << 8 | d[1];
		*HEX3_HEX0_ptr = d[2] << 24 | d[3] << 16 | d[4] << 8 | d[5];
		pos = (pos + 1) % (len - NUM_HEX);
		nanosleep(&delay, NULL);
	}

	*HEX3_HEX0_ptr = 0;
	*HEX5_HEX4_ptr = 0;
	munmap(LW_virtual, LW_BRIDGE_SPAN);
	close(fd);
	return 0;
}
