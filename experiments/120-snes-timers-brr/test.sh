#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source sources.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 brr_oracle.py vectors "$tmp/vectors.hex"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s brr_tb -o "$tmp/brr" rtl/snes_brr_sample.sv tests/brr_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/brr" "+vectors=$tmp/vectors.hex"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s brr_stream_tb -o "$tmp/stream" rtl/snes_brr_sample.sv rtl/snes_brr_snapshot.sv tests/brr_stream_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/stream"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s timers_tb -o "$tmp/timers" rtl/snes_spc_timers.sv tests/timers_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/timers"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s dsp_tb -o "$tmp/dsp" rtl/snes_dsp_config.sv tests/dsp_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/dsp"
python3 generate_audio.py "$tmp/obj.hex" "$tmp/obj.sfc"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s system_tb -o "$tmp/system" "${sources[@]}" rtl/snes_brr_sample.sv rtl/snes_brr_snapshot.sv tests/system_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/system" "+rom=$tmp/obj.hex" "+capture=${CAPTURE_FILE:-$tmp/rtl.hex}" "+pcm=${PCM_CAPTURE_FILE:-$tmp/pcm.hex}"
python3 brr_oracle.py verify "$tmp/obj.hex" "${PCM_CAPTURE_FILE:-$tmp/pcm.hex}" ${SVG_CAPTURE_FILE:+"$SVG_CAPTURE_FILE"}
