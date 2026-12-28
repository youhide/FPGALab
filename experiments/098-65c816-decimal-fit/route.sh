#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
[[ ( $# == 1 || $# == 2 ) && ! -e "$1" ]] || { echo "usage: bash route.sh NEW_OUTPUT_DIRECTORY [baseline|lookahead]" >&2; exit 2; }
out="$(realpath -m "$1")"; src="$PWD"; repo="$(realpath ../..)"
case "$out/" in "$repo/"*) echo "output must be outside the lab" >&2; exit 2;; esac
[[ "$src" =~ ^[a-zA-Z0-9_./-]+$ && "$out" =~ ^[a-zA-Z0-9_./-]+$ ]] || exit 2
source sources.sh
variant="${2:-lookahead}"
case "$variant" in baseline) sources[0]=../097-65c816-block-widths/rtl/cpu816.sv;; lookahead) ;; *) exit 2;;esac
mkdir -p "$out"
export LC_ALL=C
"${YOSYS:-yosys}" -Q -T -p "read_verilog -sv ${sources[*]}; synth_intel_alm -family cyclonev -top probe816 -nodsp; check -assert; delete t:\$scopeinfo; write_json $out/console.json; stat" > "$out/synth.log" 2>&1
cd "$out"
status=0
timeout --kill-after=5s 600s "${NEXTPNR_MISTRAL:-nextpnr-mistral}" --device 5CSEBA6U23I7 --json console.json --qsf "$src/rtl/probe.qsf" --freq 50 --seed 1 --rbf candidate.rbf --report report.json > route.log 2>&1 || status=$?
printf '%s\n' "$status" > exit.txt
# Reuse the strict acceptance rule: rejected route output must be deleted.
python3 "$src/../029-console-selftest/tests/summarize.py" "$out" > measurements.json
cat measurements.json
python3 -c 'import json,sys;sys.exit(0 if json.load(open("measurements.json"))["accepted"] else 1)'
