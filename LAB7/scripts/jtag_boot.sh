#!/bin/bash
# Boot Lab 7 Linux over JTAG (SD card untouched): load everything, then tell U-Boot to boot it.
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
RD=$ROOT/build/buildroot/images/rootfs.cpio.gz
SIZE=$(printf '%x' "$(stat -c %s "$RD")")
ARGS="console=ttyPS0,115200 earlycon g_ether.dev_addr=02:de:10:00:00:01 g_ether.host_addr=02:de:10:00:00:02"
python3 "$ROOT/scripts/uart.py" /dev/ttyUSB1 --secs ${UART_SECS:-150} --log "$ROOT/boot_uart.log" --wait "type 'stop'" \
  --send "stop\r" --send "setenv bootargs $ARGS\r" --send "bootz 0x03000000 0x06000000:$SIZE 0x02A00000\r" &
sleep 1
source /opt/Xilinx/2025.2/Vitis/settings64.sh >/dev/null
xsdb "$ROOT/scripts/jtag_boot.tcl"
wait
