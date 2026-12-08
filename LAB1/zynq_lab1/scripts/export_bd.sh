#!/bin/bash
cd "$(dirname "$0")/.."
source /opt/Xilinx/2025.2/Vivado/settings64.sh
vivado -mode batch -nojournal -log export_bd.log -source scripts/export_bd.tcl
