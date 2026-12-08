#!/bin/bash
# scripts/build_hw.sh          bitstream + XSA (+ export/hw/ps7_init.tcl)
# BD_ONLY=1 scripts/build_hw.sh  stop after the block design
set -e
cd "$(dirname "$0")/.."
source /opt/Xilinx/2025.2/Vivado/settings64.sh
vivado -mode batch -nojournal -log vivado_build.log -source scripts/create_project.tcl
