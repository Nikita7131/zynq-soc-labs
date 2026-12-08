#!/bin/bash
# scripts/build_hw.sh        package the IP, build both bitstreams + XSA
# BD_ONLY=1 scripts/build_hw.sh   stop after the block design (quick check)
set -e
cd "$(dirname "$0")/.."
source /opt/Xilinx/2025.2/Vivado/settings64.sh
vivado -mode batch -nojournal -log package_ip.log -source scripts/package_ip.tcl
vivado -mode batch -nojournal -log vivado_build.log -source scripts/create_project.tcl
