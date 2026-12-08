#!/bin/bash
cd "$(dirname "$0")/.."
BD_ONLY=1 exec scripts/build_hw.sh
