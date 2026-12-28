#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s time_tb -o "$tmp/time" rtl/snes_master_time.sv tests/time_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/time"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s paced_cpu_tb -o "$tmp/cpu" rtl/snes_master_time.sv ../101-snes-cpu-io/rtl/snes_cpu_io.sv ../100-snes-memory-aperture/rtl/snes_aperture.sv ../098-65c816-decimal-fit/rtl/cpu816.sv tests/paced_cpu_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/cpu"
