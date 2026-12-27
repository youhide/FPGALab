#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
[[ $# == 1 && ! -e "$1" ]] || { echo "usage: bash synth-baseline.sh NEW_OUTPUT_DIRECTORY" >&2; exit 2; }
out="$(realpath -m "$1")";repo="$(realpath ../..)"
case "$out/" in "$repo/"*) exit 2;; esac
mkdir -p "$out"
"${YOSYS:-yosys}" -Q -T -p "read_verilog -sv rtl/baseline_scaled_presenter.sv rtl/scanout_probe.sv; synth_intel_alm -family cyclonev -top scanout_probe -nodsp; check -assert; stat" > "$out/synth.log" 2>&1
tail -25 "$out/synth.log"
