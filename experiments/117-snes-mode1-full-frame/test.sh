#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ -z "${PRIORITY:-}" ]]; then
  PRIORITY=0 bash test.sh
  PRIORITY=1 bash test.sh
  exit 0
fi
source sources.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s pressure_tb -o "$tmp/pressure" rtl/snes_mode1_frame.sv tests/pressure_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/pressure"
python3 generate_frame.py "$tmp/obj.hex" "$tmp/obj.sfc" "${PRIORITY:-0}"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s system_tb -o "$tmp/system" "${sources[@]}" rtl/snes_mode1_frame.sv tests/system_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/system" "+rom=$tmp/obj.hex" "+capture=${CAPTURE_FILE:-$tmp/rtl.hex}" "+read_capture=${READ_CAPTURE_FILE:-$tmp/read.hex}"
python3 verify_capture.py "$tmp/obj.hex" "${CAPTURE_FILE:-$tmp/rtl.hex}" "${PRIORITY:-0}" ${PNG_CAPTURE_FILE:+"$PNG_CAPTURE_FILE"}
