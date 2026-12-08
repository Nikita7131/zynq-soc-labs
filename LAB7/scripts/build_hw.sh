#!/bin/bash
# Vivado: project + bitstream + XSA (export/system.bit, export/system.xsa)
cd "$(dirname "$0")/.."
source /opt/Xilinx/2025.2/Vivado/settings64.sh
vivado -mode batch -nojournal -log vivado_build.log -source scripts/create_project.tcl
