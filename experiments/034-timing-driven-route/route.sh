#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
[[ $# == 2 && ! -e "$1" ]] || { echo "usage: bash route.sh NEW_OUTPUT_DIRECTORY weight20|ripup|ripup-seed3|ripup-weight20" >&2; exit 2; }
out="$(realpath -m "$1")"; src="$PWD"; variant="$2"; repo="$(realpath ../..)"
case "$out/" in "$repo/"*) echo "output must be outside the lab" >&2; exit 2;; esac
[[ "$src" =~ ^[a-zA-Z0-9_./-]+$ && "$out" =~ ^[a-zA-Z0-9_./-]+$ ]] || exit 2
seed=1
case "$variant" in weight20) extra=(--placer-heap-timingweight 20);; ripup) extra=(--tmg-ripup);; ripup-seed3) seed=3; extra=(--tmg-ripup);; ripup-weight20) extra=(--tmg-ripup --placer-heap-timingweight 20);; *) exit 2;; esac
# Synthesize the exact 031 design; no need to rerun its default route.
prev="$(realpath ../029-console-selftest)"; cpu="$(realpath ../030-pipelined-cpu)"; seq="$(realpath ../031-registered-command)"
mkdir -p "$out"
cd ../022-bounded-console-pool
source ./sources.sh
replaced=0
for i in "${!sources[@]}"; do
    if [[ "${sources[i]}" == ../010-instruction-core/rtl/tiny_cpu.sv ]]; then sources[i]="$cpu/rtl/tiny_cpu.sv"; replaced=$((replaced+1)); fi
done
[[ "$replaced" == 1 ]] || exit 2
export LC_ALL=C
"${YOSYS:-yosys}" -Q -T -p "read_verilog -sv -I$prev/rtl ${sources[*]} $seq/rtl/console_selftest.sv $prev/rtl/console_probe.sv; synth_intel_alm -family cyclonev -top console_probe -nodsp; check -assert; delete t:\$scopeinfo; write_json $out/console.json; stat" > "$out/synth.log" 2>&1
cd "$out"; status=0
timeout --kill-after=5s 600s "${NEXTPNR_MISTRAL:-nextpnr-mistral}" --device 5CSEBA6U23I7 --json console.json --qsf "$prev/rtl/console_probe.qsf" --freq 50 --seed "$seed" "${extra[@]}" --rbf candidate.rbf --report report.json > route.log 2>&1 || status=$?
printf '%s\n' "$status" > exit.txt
python3 "$prev/tests/summarize.py" "$out" | python3 -c 'import json,sys; r=json.load(sys.stdin); r["variant"]=sys.argv[1]; r["seed"]=int(sys.argv[2]); print(json.dumps(r,indent=2,sort_keys=True))' "$variant" "$seed"
