#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s system_tb -o "$tmp/system" rtl/snes_confirmed_tiles.sv ../104-snes-slice-scheduler/rtl/snes_slice_controller.sv ../103-snes-memory-owner/rtl/snes_memory_owner.sv ../021-shared-page-pool/rtl/pooled_undo.sv ../016-synthesis-baseline/rtl/console_ram.sv ../102-snes-ppu-ports/rtl/snes_ppu_ports.sv ../102-snes-ppu-ports/rtl/snes_ppu_system.sv ../101-snes-cpu-io/rtl/snes_cpu_io.sv ../100-snes-memory-aperture/rtl/snes_aperture.sv ../098-65c816-decimal-fit/rtl/cpu816.sv tests/system_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/system" "+capture=${CAPTURE_FILE:-$tmp/pixels.hex}"
if [[ -n "${CAPTURE_PNG:-}" ]]; then
    python3 capture.py "${CAPTURE_FILE:-$tmp/pixels.hex}" "$CAPTURE_PNG"
fi
