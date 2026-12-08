#!/bin/bash
# tv/scripts/build_hw.sh : bitstream of part 2 (export/tv.bit)
set -e
cd "$(dirname "$0")/.."
source /opt/Xilinx/2025.2/Vivado/settings64.sh
vivado -mode batch -nojournal -log vivado_build.log -source scripts/create_project.tcl
