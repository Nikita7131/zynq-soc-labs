#!/bin/bash
cd "$(dirname "$0")/.."
source /opt/Xilinx/2025.2/Vivado/settings64.sh
BD_ONLY=1 vivado -mode batch -nojournal -log bd_check.log -source scripts/create_project.tcl
