#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
[[ $# -ge 1 && $# -le 2 && ! -e "$1" ]] || { echo "usage: bash route.sh NEW_OUTPUT_DIRECTORY [SEED]" >&2; exit 2; }
seed="${2:-1}"; [[ "$seed" =~ ^[1-3]$ ]] || exit 2
out="$(realpath -m "$1")"; src="$PWD"; prev="$(realpath ../029-console-selftest)"; cpu="$(realpath ../030-pipelined-cpu)"; seq="$(realpath ../031-registered-command)"; repo="$(realpath ../..)"
case "$out/" in "$repo/"*) echo "output must be outside the lab" >&2; exit 2;; esac
[[ "$src" =~ ^[a-zA-Z0-9_./-]+$ && "$out" =~ ^[a-zA-Z0-9_./-]+$ ]] || exit 2
mkdir -p "$out"
cd ../022-bounded-console-pool
source ./sources.sh
replaced=0; replace_ctrl=0
for i in "${!sources[@]}"; do
    if [[ "${sources[i]}" == ../010-instruction-core/rtl/tiny_cpu.sv ]]; then sources[i]="$cpu/rtl/tiny_cpu.sv"; replaced=$((replaced+1)); fi
    if [[ "${sources[i]}" == ../009-hybrid-state/rtl/hybrid_rollback.sv ]]; then sources[i]="$src/rtl/hybrid_rollback.sv"; replace_ctrl=$((replace_ctrl+1)); fi
done
[[ "$replace_ctrl" == 1 ]] || { echo "expected exactly one controller source replacement" >&2; exit 2; }
[[ "$replaced" == 1 ]] || { echo "expected exactly one CPU source replacement" >&2; exit 2; }
export LC_ALL=C
"${YOSYS:-yosys}" -Q -T -p "read_verilog -sv -I$prev/rtl ${sources[*]} $seq/rtl/console_selftest.sv $prev/rtl/console_probe.sv; synth_intel_alm -family cyclonev -top console_probe -nodsp; check -assert; delete t:\$scopeinfo; write_json $out/console.json; stat" > "$out/synth.log" 2>&1
cd "$out"
status=0
timeout --kill-after=5s 600s "${NEXTPNR_MISTRAL:-nextpnr-mistral}" --device 5CSEBA6U23I7 --json console.json --qsf "$prev/rtl/console_probe.qsf" --freq 50 --seed "$seed" --rbf candidate.rbf --report report.json > route.log 2>&1 || status=$?
printf '%s\n' "$status" > exit.txt
python3 "$prev/tests/summarize.py" "$out" | python3 -c 'import json,sys; r=json.load(sys.stdin); r["seed"]=int(sys.argv[1]); print(json.dumps(r,indent=2,sort_keys=True))' "$seed"
