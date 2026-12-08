# Lab 7 for Smart ZYNQ SP: build the user programs and kernel modules for the board.
# (The Buildroot rootfs has no gcc on the board, so `make` replaces the on-board
#  `gcc helloworld.c -o helloworld` / `make` steps of the DE1-SoC manual.)
ROOT     := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/..)
KDIR     := $(ROOT)/sw/linux-xlnx
CC       := $(ROOT)/build/buildroot/host/bin/arm-linux-gcc
KCROSS   := /opt/Xilinx/2025.2/gnu/aarch32/lin/gcc-arm-linux-gnueabi/bin/arm-linux-gnueabihf-
CFLAGS   := -O2 -Wall -I$(CURDIR)/include
OUT      := $(CURDIR)/out

PROGS    := helloworld/helloworld increment_leds/increment_leds task1_running_led/running_led
MODS     := pushbutton_irq_handler task2_key_counter

all: progs modules

progs: $(addprefix $(OUT)/,$(notdir $(PROGS)))

$(OUT)/%: | $(OUT)
	$(CC) $(CFLAGS) -o $@ $(filter %/$*.c,$(addsuffix .c,$(PROGS)))

$(OUT):
	mkdir -p $@

modules: | $(OUT)
	for m in $(MODS); do \
	  $(MAKE) -C $(KDIR) ARCH=arm CROSS_COMPILE=$(KCROSS) M=$(CURDIR)/$$m \
	    EXTRA_CFLAGS=-I$(CURDIR)/include modules || exit 1; \
	  cp $(CURDIR)/$$m/*.ko $(OUT)/; \
	done

clean:
	rm -rf $(OUT)
	for m in $(MODS); do $(MAKE) -C $(KDIR) M=$(CURDIR)/$$m clean; done

.PHONY: all progs modules clean
