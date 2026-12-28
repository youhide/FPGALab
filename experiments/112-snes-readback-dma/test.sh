#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source sources.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 generate_readback.py "$tmp/readback.hex"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s ports_tb -o "$tmp/ports" rtl/snes_ppu_readback.sv tests/ports_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/ports"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s dma_tb -o "$tmp/dma" rtl/snes_bidirectional_dma.sv tests/dma_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/dma"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s system_tb -o "$tmp/system" "${sources[@]}" tests/system_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/system" "+rom=$tmp/readback.hex" "+capture=${CAPTURE_FILE:-$tmp/rtl.hex}"
