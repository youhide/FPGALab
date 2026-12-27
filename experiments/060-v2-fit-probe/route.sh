#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
[[ $# -ge 1 && $# -le 2 && ! -e "$1" ]] || { echo "usage: bash route.sh NEW_OUTPUT_DIRECTORY [SEED]" >&2; exit 2; }
seed="${2:-3}"; [[ "$seed" =~ ^[1-3]$ ]] || exit 2
out="$(realpath -m "$1")";src="$PWD";repo="$(realpath ../..)"
case "$out/" in "$repo/"*) echo "output must be outside the lab" >&2;exit 2;;esac
[[ "$src" =~ ^[a-zA-Z0-9_./-]+$ && "$out" =~ ^[a-zA-Z0-9_./-]+$ ]] || exit 2
mkdir -p "$out";export LC_ALL=C
cd ../045-mister-core-adapter
source "$src/sources.sh"
"${YOSYS:-yosys}" -Q -T -p "read_verilog -sv ${sources[*]} ../032-hps-gp-probe/rtl/hps_primitive.sv $src/rtl/hps_word_probe.sv $src/rtl/v2_console_probe.sv; synth_intel_alm -family cyclonev -top v2_console_probe -nodsp; check -assert; delete t:\$scopeinfo; write_json $out/console.json; stat" > "$out/synth.log" 2>&1
cd "$out";status=0
timeout --kill-after=5s 600s "${NEXTPNR_MISTRAL:-nextpnr-mistral}" --device 5CSEBA6U23I7 --json console.json --qsf "$src/rtl/v2_console_probe.qsf" --freq 50 --seed "$seed" --tmg-ripup --rbf candidate.rbf --report report.json > route.log 2>&1 || status=$?
printf '%s\n' "$status" > exit.txt
python3 "$src/../029-console-selftest/tests/summarize.py" "$out" | python3 -c 'import json,sys;r=json.load(sys.stdin);r["seed"]=int(sys.argv[1]);r["variant"]="ripup";print(json.dumps(r,indent=2,sort_keys=True))' "$seed"
