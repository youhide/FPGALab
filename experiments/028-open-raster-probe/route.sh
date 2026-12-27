#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
[[ $# == 1 ]] || { echo "usage: bash route.sh OUTPUT_DIRECTORY" >&2; exit 2; }
[[ ! -e "$1" ]] || { echo "output directory must not already exist" >&2; exit 2; }
out="$(realpath -m "$1")"
repo="$(realpath ../..)"
case "$out/" in "$repo/"*) echo "output must be outside the lab repository" >&2; exit 2;; esac
src="$PWD"
[[ "$src" =~ ^[a-zA-Z0-9_./-]+$ && "$out" =~ ^[a-zA-Z0-9_./-]+$ ]] || { echo "unsafe path characters" >&2; exit 2; }
mkdir -p "$out"
yosys="${YOSYS:-yosys}"
nextpnr="${NEXTPNR_MISTRAL:-nextpnr-mistral}"
export LC_ALL=C
cd "$src/../023-board-selftest"
"$yosys" -Q -T -p "read_verilog -sv $src/rtl/raster_probe.sv ../024-board-status-video/rtl/status_top.sv ../024-board-status-video/rtl/status_video.sv rtl/board_selftest.sv ../001-frame-sync/rtl/rally.sv ../003-rollback-engine/rtl/rollback_engine.sv; synth_intel_alm -family cyclonev -top raster_probe -nodsp; check -assert; delete t:\$scopeinfo; write_json $out/raster.json; stat" > "$out/synth.log" 2>&1
"$yosys" -Q -T -p "read_verilog -sv $src/rtl/raster_registered.sv ../024-board-status-video/rtl/status_video.sv rtl/board_selftest.sv ../001-frame-sync/rtl/rally.sv ../003-rollback-engine/rtl/rollback_engine.sv; synth_intel_alm -family cyclonev -top raster_registered -nodsp; check -assert; delete t:\$scopeinfo; write_json $out/raster-registered.json; stat" > "$out/registered-synth.log" 2>&1
cd "$out"
for seed in 1 2 3; do
    status=0
    timeout --kill-after=5s 240s "$nextpnr" --device 5CSEBA6U23I7 --json raster.json --qsf "$src/rtl/raster_probe.qsf" --freq 50 --seed "$seed" --rbf "candidate-$seed.rbf" --report "report-$seed.json" > "route-$seed.log" 2>&1 || status=$?
    printf '%s\n' "$status" > "exit-$seed.txt"
    if [[ "$status" != 0 ]]; then rm -f "candidate-$seed.rbf"; fi
done
status=0
timeout --kill-after=5s 240s "$nextpnr" --device 5CSEBA6U23I7 --json raster-registered.json --qsf "$src/rtl/raster_probe.qsf" --freq 50 --seed 1 --rbf candidate-registered.rbf --report report-registered.json > route-registered.log 2>&1 || status=$?
printf '%s\n' "$status" > exit-registered.txt
if [[ "$status" != 0 ]]; then rm -f candidate-registered.rbf; fi
python3 "$src/tests/summarize.py" "$out"
