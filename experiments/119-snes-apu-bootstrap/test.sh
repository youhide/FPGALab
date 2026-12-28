#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source sources.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s apu_tb -o "$tmp/apu" rtl/snes_apu_engine.sv tests/apu_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/apu"
python3 generate_apu.py "$tmp/obj.hex" "$tmp/obj.sfc"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s system_tb -o "$tmp/system" "${sources[@]}" tests/system_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/system" "+rom=$tmp/obj.hex" "+capture=${CAPTURE_FILE:-$tmp/rtl.hex}"
python3 ../118-snes-hdma/generate_hdma.py "$tmp/hdma.hex"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s hdma_replay_tb -o "$tmp/hdma" "${sources[@]}" ../117-snes-mode1-full-frame/rtl/snes_mode1_frame.sv tests/hdma_replay_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/hdma" "+rom=$tmp/hdma.hex" "+capture=${HDMA_CAPTURE_FILE:-$tmp/hdma-rtl.hex}" "+read_capture=${HDMA_READ_CAPTURE_FILE:-$tmp/hdma-read.hex}"
python3 ../118-snes-hdma/verify_capture.py "$tmp/hdma.hex" "${HDMA_CAPTURE_FILE:-$tmp/hdma-rtl.hex}"
