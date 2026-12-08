#!/bin/bash
# FSBL + device tree (xsct) -> U-Boot, kernel, boot.scr, BOOT.BIN (build_boot.sh) -> cpio rootfs
set -e
cd "$(dirname "$0")/.."
source /opt/Xilinx/2025.2/Vitis/settings64.sh
xsct scripts/gen_fsbl_dts.tcl
scripts/build_boot.sh
scripts/build_rootfs.sh
