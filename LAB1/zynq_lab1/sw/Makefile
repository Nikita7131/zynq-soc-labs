# Programs for the MicroBlaze in mb_system (8 KB LMB BRAM at 0x0).
#   make            -> lights/lights.elf running_light/running_light.elf dotprod/dotprod.elf
MB    ?= /opt/Xilinx/2025.2/gnu/microblaze/lin/bin/mb-
CC     = $(MB)gcc
OBJDUMP= $(MB)objdump
# Must match the core: little endian (AXI), HW multiplier, no barrel shifter, no divider
CPUFLAGS = -mcpu=v11.0 -mlittle-endian -mno-xl-soft-mul -mxl-soft-div -mno-xl-barrel-shift
CFLAGS   = $(CPUFLAGS) -O1 -g -Wall -ffreestanding
LDFLAGS  = $(CPUFLAGS) -nostdlib -nostartfiles -T common/lmb.ld -Wl,--gc-sections

ELFS = lights/lights.elf running_light/running_light.elf dotprod/dotprod.elf
all: $(ELFS) $(ELFS:.elf=.lst)

lights/lights.elf: lights/lights.S common/lmb.ld
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $<
dotprod/dotprod.elf: dotprod/dotprod.S common/lmb.ld
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $<
running_light/running_light.elf: common/crt0.S running_light/main.c common/lmb.ld
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ common/crt0.S running_light/main.c -lgcc

%.lst: %.elf
	$(OBJDUMP) -d -S $< > $@

clean:
	rm -f $(ELFS) $(ELFS:.elf=.lst)
.PHONY: all clean
