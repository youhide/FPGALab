#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src="$PWD"; cpu="$(realpath ../030-pipelined-cpu)";gp="$(realpath ../035-gp-mailbox)"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
python3 ../013-console-integration/tests/reference.py > "$tmp/reference.txt"
cd ../022-bounded-console-pool
source ./sources.sh
replaced=0
for i in "${!sources[@]}"; do
    if [[ "${sources[i]}" == ../010-instruction-core/rtl/tiny_cpu.sv ]]; then sources[i]="$cpu/rtl/tiny_cpu.sv"; replaced=$((replaced+1)); fi
done
[[ "$replaced" == 1 ]] || exit 2
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s hps_console_tb -o "$tmp/probe" "${sources[@]}" "$gp/rtl/gp_mailbox.sv" "$src/rtl/hps_console_probe.sv" "$src/tests/hps_behavioral_stub.sv" "$src/tests/hps_console_tb.sv"
timeout --kill-after=2s 60s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/probe" +reference="$tmp/reference.txt"
