#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
source ./sources.sh
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s ram_tb -o "$tmp/ram" rtl/console_ram.sv tests/ram_tb.sv
timeout --kill-after=2s 20s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/ram"
python3 ../013-console-integration/tests/reference.py > "$tmp/reference.txt"
for shared in 0 1; do
  echo "Console video shared clock: $shared"
  "${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s synth_console_tb -P synth_console_tb.VIDEO_SHARED_CLOCK="$shared" -o "$tmp/console" "${sources[@]}" tests/synth_console_tb.sv
  timeout --kill-after=2s 60s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/console" +reference="$tmp/reference.txt" +capture="${CAPTURE_PATH:-$tmp/console.ppm}" +pcm="$tmp/samples.txt"
done
