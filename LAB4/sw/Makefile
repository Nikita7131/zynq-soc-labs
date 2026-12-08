# Programs for Computer_System (Lab 4), ARM Cortex-A9
#   simple_program.elf      - assembly, linked for DDR (like Lab 3)
#   semihosting_example.axf - C + newlib with semihosting (rdimon), run with scripts/semihost.tcl
#   semihosting_leds.axf    - individual task
GNU   ?= /opt/Xilinx/2025.2/gnu/aarch32/lin/gcc-arm-none-eabi/bin/arm-none-eabi-
CC     = $(GNU)gcc
OBJDUMP= $(GNU)objdump
ASFLAGS = -mcpu=cortex-a9 -marm -g -I. -nostdlib -nostartfiles -T common/ddr.ld -Wl,--build-id=none
# newlib for ARMv7-A without FPU, semihosting (rdimon); program from 0x00100000 in DDR;
# entry _sys_start (System mode) -> rdimon _start -> main
CFLAGS  = -mcpu=cortex-a9 -marm -mfloat-abi=soft -O1 -g -Wall -I. --specs=rdimon.specs \
          -Wl,-Ttext-segment=0x00100000 -Wl,-e,_sys_start -Wl,--build-id=none

ELFS = simple_program/simple_program.elf semihosting_example/semihosting_example.axf \
       semihosting_leds/semihosting_leds.axf
all: $(ELFS) $(addsuffix .lst,$(basename $(ELFS)))

simple_program/simple_program.elf: simple_program/simple_program.s address_map_arm.s common/ddr.ld
	$(CC) $(ASFLAGS) -o $@ $<
%.axf: %.c common/sys_start.s address_map_arm.h
	$(CC) $(CFLAGS) -o $@ common/sys_start.s $<

%.lst: %.elf
	$(OBJDUMP) -d -S $< > $@
%.lst: %.axf
	$(OBJDUMP) -d -S $< > $@

clean:
	rm -f $(ELFS) $(addsuffix .lst,$(basename $(ELFS)))
.PHONY: all clean
