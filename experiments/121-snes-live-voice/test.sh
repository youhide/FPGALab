#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source sources.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s pcm_history_tb -o "$tmp/history" rtl/snes_pcm_history.sv tests/pcm_history_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/history"
python3 generate_voice.py "$tmp/obj.hex" "$tmp/obj.sfc"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s system_tb -o "$tmp/system" "${sources[@]}" tests/system_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/system" "+rom=$tmp/obj.hex" "+pcm=${PCM_CAPTURE_FILE:-$tmp/pcm.hex}"
python3 verify_pcm.py "$tmp/obj.hex" "${PCM_CAPTURE_FILE:-$tmp/pcm.hex}" -
