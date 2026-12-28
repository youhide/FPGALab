#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s ports_tb -o "$tmp/ports" rtl/snes_ppu_ports.sv tests/ports_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/ports"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s system_tb -o "$tmp/system" rtl/snes_ppu_ports.sv rtl/snes_ppu_system.sv ../101-snes-cpu-io/rtl/snes_cpu_io.sv ../100-snes-memory-aperture/rtl/snes_aperture.sv ../098-65c816-decimal-fit/rtl/cpu816.sv tests/system_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/system" "+capture=${CAPTURE_FILE:-$tmp/tile.hex}"
if [[ -n "${CAPTURE_PNG:-}" ]]; then
    python3 capture.py "${CAPTURE_FILE:-$tmp/tile.hex}" "$CAPTURE_PNG"
fi
