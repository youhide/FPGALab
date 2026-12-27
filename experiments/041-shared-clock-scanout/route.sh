#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
[[ $# == 1 && ! -e "$1" ]] || { echo "usage: bash route.sh NEW_OUTPUT_DIRECTORY" >&2; exit 2; }
out="$(realpath -m "$1")";src="$PWD";repo="$(realpath ../..)"
case "$out/" in "$repo/"*) echo "output must be outside the lab" >&2; exit 2;; esac
[[ "$src" =~ ^[a-zA-Z0-9_./-]+$ && "$out" =~ ^[a-zA-Z0-9_./-]+$ ]] || exit 2
mkdir -p "$out";export LC_ALL=C
"${YOSYS:-yosys}" -Q -T -p "read_verilog -sv rtl/scaled_presenter.sv rtl/scanout_probe.sv; synth_intel_alm -family cyclonev -top scanout_probe -nodsp; check -assert; delete t:\$scopeinfo; write_json $out/scanout.json; stat" > "$out/synth.log" 2>&1
cd "$out";status=0
timeout --kill-after=5s 600s "${NEXTPNR_MISTRAL:-nextpnr-mistral}" --device 5CSEBA6U23I7 --json scanout.json --qsf "$src/rtl/scanout_probe.qsf" --freq 50 --seed 3 --tmg-ripup --rbf candidate.rbf --report report.json > route.log 2>&1 || status=$?
printf '%s\n' "$status" > exit.txt
python3 "$src/../029-console-selftest/tests/summarize.py" "$out" | python3 -c 'import json,sys;r=json.load(sys.stdin);r["seed"]=3;r["variant"]="ripup";print(json.dumps(r,indent=2,sort_keys=True))'
