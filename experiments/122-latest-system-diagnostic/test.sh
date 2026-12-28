#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source sources.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 ../121-snes-live-voice/generate_voice.py "$tmp/voice.hex"
for i in "${!sources[@]}"; do sources[$i]="$(realpath "${sources[$i]}")"; done
tb="$(realpath tests/diagnostic_tb.sv)"
bad_tb="$(realpath tests/bad_oracle_tb.sv)"
cd "$tmp"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s diagnostic_tb -o "$tmp/diagnostic" "${sources[@]}" "$tb"
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/diagnostic"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s bad_oracle_tb -o "$tmp/bad" "${sources[@]}" "$bad_tb"
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/bad"
