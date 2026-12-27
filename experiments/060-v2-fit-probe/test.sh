#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")";src="$PWD"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
python3 ../013-console-integration/tests/reference.py > "$tmp/reference.txt"
cd ../045-mister-core-adapter
source "$src/sources.sh"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s v2_console_tb -o "$tmp/probe" "${sources[@]}" "$src/rtl/hps_word_probe.sv" "$src/rtl/v2_console_probe.sv" ../036-hps-console-probe/tests/hps_behavioral_stub.sv "$src/tests/v2_console_tb.sv"
timeout --kill-after=2s 180s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/probe" +reference="$tmp/reference.txt"
