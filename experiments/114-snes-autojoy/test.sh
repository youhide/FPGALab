#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source sources.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 generate_autojoy.py "$tmp/joy.hex"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s autojoy_tb -o "$tmp/auto" rtl/snes_autojoy_io.sv tests/autojoy_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/auto"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s system_tb -o "$tmp/system" "${sources[@]}" tests/system_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/system" "+rom=$tmp/joy.hex" "+capture=${CAPTURE_FILE:-$tmp/rtl.hex}"
