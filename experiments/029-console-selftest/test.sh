#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src="$PWD"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 tests/generate_oracle.py "$tmp/oracle.svh"
cmp rtl/oracle.svh "$tmp/oracle.svh"
python3 ../013-console-integration/tests/reference.py > "$tmp/reference.txt"
capture="${CAPTURE_PATH:-$tmp/pixels.txt}"
cd ../022-bounded-console-pool
source ./sources.sh
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -I "$src/rtl" -s console_selftest_tb -o "$tmp/selftest" "${sources[@]}" "$src/rtl/console_selftest.sv" "$src/rtl/console_probe.sv" "$src/tests/console_selftest_tb.sv"
timeout --kill-after=2s 120s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/selftest" +reference="$tmp/reference.txt" +capture="$capture"
