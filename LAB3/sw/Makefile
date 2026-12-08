# ARM Cortex-A9 programs for the Smart ZYNQ SP Computer (the samples of Lab 3).
# Counterpart of the makefile Monitor Program writes: assemble, link for DDR,
# produce .elf (loaded by xsdb) and a listing .lst (the Disassembly window).
GNU   ?= /opt/Xilinx/2025.2/gnu/aarch32/lin/gcc-arm-none-eabi/bin/arm-none-eabi-
CC     = $(GNU)gcc
OBJDUMP= $(GNU)objdump
ASFLAGS = -mcpu=cortex-a9 -marm -g -I. -nostdlib -nostartfiles -T common/ddr.ld -Wl,--build-id=none

ELFS = simple_program/simple_program.elf getting_started/getting_started.elf \
       interrupt_example/interrupt_example.elf a9_timer/a9_timer.elf
all: $(ELFS) $(ELFS:.elf=.lst)

simple_program/simple_program.elf: simple_program/simple_program.s address_map_arm.s common/ddr.ld
	$(CC) $(ASFLAGS) -o $@ $<
getting_started/getting_started.elf: getting_started/getting_started.s address_map_arm.s common/ddr.ld
	$(CC) $(ASFLAGS) -o $@ $<
a9_timer/a9_timer.elf: a9_timer/a9_timer.s address_map_arm.s common/ddr.ld
	$(CC) $(ASFLAGS) -o $@ $<
interrupt_example/interrupt_example.elf: interrupt_example/interrupt_example.s \
		interrupt_example/exceptions.s interrupt_example/isr.s address_map_arm.s common/ddr.ld
	$(CC) $(ASFLAGS) -o $@ interrupt_example/interrupt_example.s \
		interrupt_example/exceptions.s interrupt_example/isr.s

%.lst: %.elf
	$(OBJDUMP) -d -S $< > $@

clean:
	rm -f $(ELFS) $(ELFS:.elf=.lst)
.PHONY: all clean
