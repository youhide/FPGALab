#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source sources.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 generate_math.py "$tmp/math.hex"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s math_tb -o "$tmp/math" rtl/snes_cpu_math.sv tests/math_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/math"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s system_tb -o "$tmp/system" "${sources[@]}" tests/system_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/system" "+rom=$tmp/math.hex" "+capture=${CAPTURE_FILE:-$tmp/rtl.hex}"
