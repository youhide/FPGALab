#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
[[ $# == 1 && ! -e "$1" ]] || { echo "usage: bash route.sh NEW_OUTPUT_DIRECTORY" >&2; exit 2; }
out="$(realpath -m "$1")"; src="$PWD"; repo="$(realpath ../..)"
case "$out/" in "$repo/"*) echo "output must be outside the lab" >&2; exit 2;; esac
[[ "$src" =~ ^[a-zA-Z0-9_./-]+$ && "$out" =~ ^[a-zA-Z0-9_./-]+$ ]] || exit 2
mkdir -p "$out"
cd ../022-bounded-console-pool
source ./sources.sh
export LC_ALL=C
"${YOSYS:-yosys}" -Q -T -p "read_verilog -sv -I$src/rtl ${sources[*]} $src/rtl/console_selftest.sv $src/rtl/console_probe.sv; synth_intel_alm -family cyclonev -top console_probe -nodsp; check -assert; delete t:\$scopeinfo; write_json $out/console.json; stat" > "$out/synth.log" 2>&1
cd "$out"
status=0
timeout --kill-after=5s 600s "${NEXTPNR_MISTRAL:-nextpnr-mistral}" --device 5CSEBA6U23I7 --json console.json --qsf "$src/rtl/console_probe.qsf" --freq 50 --seed 1 --rbf candidate.rbf --report report.json > route.log 2>&1 || status=$?
printf '%s\n' "$status" > exit.txt
python3 "$src/tests/summarize.py" "$out"
