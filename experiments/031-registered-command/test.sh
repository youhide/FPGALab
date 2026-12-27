#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src="$PWD"; prev="$(realpath ../029-console-selftest)"; cpu="$(realpath ../030-pipelined-cpu)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 "$prev/tests/generate_oracle.py" "$tmp/oracle.svh"
cmp "$prev/rtl/oracle.svh" "$tmp/oracle.svh"
python3 ../013-console-integration/tests/reference.py > "$tmp/reference.txt"
capture="${CAPTURE_PATH:-$tmp/pixels.txt}"
cd ../022-bounded-console-pool
source ./sources.sh
replaced=0
for i in "${!sources[@]}"; do
    if [[ "${sources[i]}" == ../010-instruction-core/rtl/tiny_cpu.sv ]]; then sources[i]="$cpu/rtl/tiny_cpu.sv"; replaced=$((replaced+1)); fi
done
[[ "$replaced" == 1 ]] || { echo "expected exactly one CPU source replacement" >&2; exit 2; }
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -I "$prev/rtl" -s console_selftest_tb -s command_boundary_monitor -o "$tmp/selftest" "${sources[@]}" "$src/rtl/console_selftest.sv" "$prev/rtl/console_probe.sv" "$prev/tests/console_selftest_tb.sv" "$src/tests/command_boundary_monitor.sv"
timeout --kill-after=2s 120s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/selftest" +reference="$tmp/reference.txt" +capture="$capture"
