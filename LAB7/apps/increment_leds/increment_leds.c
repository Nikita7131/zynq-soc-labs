/* Increment the value shown on the red LEDs (LEDR) by one.
 * Port of the DE1-SoC "increment_leds" tutorial program: the lightweight
 * bridge is mapped through /dev/mem, only the base address differs. */
#include <stdio.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/mman.h>
#include "address_map_zynq.h"

static void *map_physical(int fd, unsigned int base, unsigned int span)
{
	void *virtual_base = mmap(NULL, span, PROT_READ | PROT_WRITE, MAP_SHARED, fd, base);
	if (virtual_base == MAP_FAILED) {
		printf("ERROR: mmap() failed...\n");
		return NULL;
	}
	return virtual_base;
}

int main(void)
{
	volatile int *LEDR_ptr;
	int fd;
	void *LW_virtual;

	if ((fd = open("/dev/mem", O_RDWR | O_SYNC)) == -1) {
		printf("ERROR: could not open \"/dev/mem\"...\n");
		return -1;
	}
	LW_virtual = map_physical(fd, LW_BRIDGE_BASE, LW_BRIDGE_SPAN);
	if (LW_virtual == NULL) {
		close(fd);
		return -1;
	}

	LEDR_ptr = (int *)((char *)LW_virtual + LEDR_BASE);
	*LEDR_ptr = *LEDR_ptr + 1;
	printf("LEDR = 0x%03x\n", *LEDR_ptr & 0x3FF);

	munmap(LW_virtual, LW_BRIDGE_SPAN);
	close(fd);
	return 0;
}
