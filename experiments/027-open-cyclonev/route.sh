#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
[[ $# == 1 ]] || { echo "usage: bash route.sh OUTPUT_DIRECTORY" >&2; exit 2; }
[[ ! -e "$1" ]] || { echo "output directory must not already exist" >&2; exit 2; }
out="$(realpath -m "$1")"
repo="$(realpath ../..)"
case "$out/" in "$repo/"*) echo "output must be outside the lab repository" >&2; exit 2;; esac
src="$PWD"
# Yosys command strings below use unquoted absolute paths.
[[ "$src" =~ ^[a-zA-Z0-9_./-]+$ && "$out" =~ ^[a-zA-Z0-9_./-]+$ ]] || { echo "paths must use only alphanumeric, underscore, dot, slash or hyphen characters" >&2; exit 2; }
mkdir -p "$out"
yosys="${YOSYS:-yosys}"
nextpnr="${NEXTPNR_MISTRAL:-nextpnr-mistral}"
export LC_ALL=C
cd "$out"
"$yosys" -Q -T -p "read_verilog $src/rtl/blink.v; synth_intel_alm -family cyclonev -top blink -nodsp; check -assert; write_json blink.json" > blink-synth.log 2>&1
# The self-test reads the immutable ROM of study 023 relative to the working directory.
cd "$src/../023-board-selftest"
"$yosys" -Q -T -p "read_verilog -sv $src/rtl/selftest_probe.sv rtl/board_selftest.sv ../001-frame-sync/rtl/rally.sv ../003-rollback-engine/rtl/rollback_engine.sv; synth_intel_alm -family cyclonev -top selftest_probe -nodsp; check -assert; write_json $out/selftest.json" > "$out/selftest-synth.log" 2>&1
cd "$out"
python3 - <<'PY'
import json
d=json.load(open('selftest.json'))
# Yosys 0.52 emits metadata-only scopeinfo cells; the netlist logic is unchanged.
for m in d['modules'].values():
    for n,c in list(m.get('cells',{}).items()):
        if c['type']=='$scopeinfo': del m['cells'][n]
with open('selftest-route.json','w') as f: json.dump(d,f)
PY
for design in blink selftest; do
    if [[ "$design" == blink ]]; then net=blink.json; pins=blink.qsf; else net=selftest-route.json; pins=selftest_probe.qsf; fi
    timeout --kill-after=5s 240s "$nextpnr" --device 5CSEBA6U23I7 --json "$net" --qsf "$src/rtl/$pins" --freq 50 --seed 1 --rbf "$design.rbf" --report "$design-report.json" > "$design-route.log" 2>&1
done
# Only measurements and hashes are extracted; keep raw RBF/report files local.
python3 "$src/tests/summarize.py" "$out" > "$out/summary.json"
cat "$out/summary.json"
