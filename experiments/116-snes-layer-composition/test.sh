#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ -z "${MODE:-}" ]]; then
  MODE=0 bash test.sh
  MODE=1 bash test.sh
  exit 0
fi
source sources.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 generate_layers.py "$tmp/obj.hex" "$tmp/obj.sfc" "${MODE:-0}"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s system_tb -o "$tmp/system" "${sources[@]}" rtl/snes_layer_crop.sv tests/system_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/system" "+rom=$tmp/obj.hex" "+capture=${CAPTURE_FILE:-$tmp/rtl.hex}" "+read_capture=${READ_CAPTURE_FILE:-$tmp/read.hex}"
python3 verify_capture.py "$tmp/obj.hex" "${CAPTURE_FILE:-$tmp/rtl.hex}" "${MODE:-0}" ${PNG_CAPTURE_FILE:+"$PNG_CAPTURE_FILE"}
