#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source sources.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s hdma_tb -o "$tmp/hdma" rtl/snes_hdma_channel.sv tests/hdma_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/hdma"
python3 generate_hdma.py "$tmp/obj.hex" "$tmp/obj.sfc"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s system_tb -o "$tmp/system" "${sources[@]}" ../117-snes-mode1-full-frame/rtl/snes_mode1_frame.sv tests/system_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/system" "+rom=$tmp/obj.hex" "+capture=${CAPTURE_FILE:-$tmp/rtl.hex}" "+read_capture=${READ_CAPTURE_FILE:-$tmp/read.hex}"
python3 verify_capture.py "$tmp/obj.hex" "${CAPTURE_FILE:-$tmp/rtl.hex}" ${PNG_CAPTURE_FILE:+"$PNG_CAPTURE_FILE"}
