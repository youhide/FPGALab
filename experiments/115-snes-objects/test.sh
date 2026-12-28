#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source sources.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s oam_tb -o "$tmp/oam" rtl/snes_oam_ports.sv tests/oam_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/oam"
python3 generate_obj.py "$tmp/obj.hex"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s system_tb -o "$tmp/system" "${sources[@]}" rtl/snes_obj_crop.sv tests/system_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/system" "+rom=$tmp/obj.hex" "+capture=${CAPTURE_FILE:-$tmp/rtl.hex}" "+read_capture=${READ_CAPTURE_FILE:-$tmp/read.hex}"
python3 verify_capture.py "$tmp/obj.hex" "${CAPTURE_FILE:-$tmp/rtl.hex}" ${PNG_CAPTURE_FILE:+"$PNG_CAPTURE_FILE"}
