# MKR program for MicroBlaze (32 KB LMB BRAM at 0x0)
MB    ?= /opt/Xilinx/2025.2/gnu/microblaze/lin/bin/mb-
CC     = $(MB)gcc
OBJDUMP= $(MB)objdump
# must match the core: little endian, HW multiplier, divider and barrel shifter
CPUFLAGS = -mcpu=v11.0 -mlittle-endian -mno-xl-soft-mul -mno-xl-soft-div -mxl-barrel-shift
CFLAGS   = $(CPUFLAGS) -O2 -g -Wall -ffreestanding
LDFLAGS  = $(CPUFLAGS) -nostdlib -nostartfiles -T common/lmb.ld -Wl,--gc-sections

all: mkr/mkr.elf mkr/mkr.lst
mkr/mkr.elf: common/crt0.S mkr/mkr.c common/lmb.ld
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ common/crt0.S mkr/mkr.c -lgcc
%.lst: %.elf
	$(OBJDUMP) -d -S $< > $@
clean:
	rm -f mkr/mkr.elf mkr/mkr.lst
.PHONY: all clean
