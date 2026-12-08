#!/bin/bash
# run the Vivado build as a memory-capped job (one Vivado at a time)
cd "$(dirname "$0")/.."
exec ~/FPGA/pavlink_reports/tools/heavy_run.sh lab6build3 4G "$PWD" "$PWD/scripts/build_hw.sh"
