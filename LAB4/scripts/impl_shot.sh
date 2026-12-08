#!/bin/bash
cd "$(dirname "$0")/.."
source /opt/Xilinx/2025.2/Vivado/settings64.sh
exec vivado -mode gui -nojournal -log vivado_shot.log -source scripts/impl_shot.tcl
