#!/bin/bash
cd "$(dirname "$0")/.."
source /opt/Xilinx/2025.2/Vivado/settings64.sh
vivado -mode batch -nojournal -log package_ip.log -source scripts/package_ip.tcl
