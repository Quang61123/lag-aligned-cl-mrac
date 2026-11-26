#!/bin/bash
set -e
S=${SITL_DIR:-$(cd "$(dirname "$0")" && pwd)}   # this sitl/ folder
B=${BUILD_DIR:-/tmp/clmrac_portcheck}; mkdir -p "$B" && cd "$B"
cp $S/core/*.hpp $S/core/port_check.cpp . 2>/dev/null || true
cp $S/px4_patch/cl_mrac/cl_mrac_core.hpp . 2>/dev/null || true
ls
g++ -O2 -std=c++17 -o port_check port_check.cpp
./port_check $S/port_check | tee $S/port_check_result.txt
