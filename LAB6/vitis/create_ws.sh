#!/bin/bash
cd "$(dirname "$0")/.."
source /opt/Xilinx/2025.2/Vitis/settings64.sh
vitis -s vitis/create_ws.py > vitis/create_ws.log 2>&1
