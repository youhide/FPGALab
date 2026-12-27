#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ $# != 1 ]]; then echo "usage: bash synth.sh OUTPUT_DIR" >&2; exit 2; fi
mkdir -p "$1";out="$(realpath "$1")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
for top in fixed_ram_top pooled_ram_top;do
    "${YOSYS:-yosys}" -Q -T -p "read_verilog -sv rtl/pooled_undo.sv rtl/pooled_ram_top.sv rtl/fixed_ram_top.sv ../008-page-undo/rtl/page_undo.sv ../010-instruction-core/rtl/memory_arbiter.sv ../016-synthesis-baseline/rtl/console_ram.sv; synth_intel_alm -family cyclonev -top $top -noiopad -noclkbuf; check -assert; tee -o $tmp/$top.json stat -json" > "$out/$top.log" 2>&1
    cp "$tmp/$top.json" "$out/$top.json"
    python3 - "$top" "$out/$top.json" <<'PY'
import json,sys
d=json.load(open(sys.argv[2]))
print(sys.argv[1],json.dumps(d["design"]["num_cells_by_type"],sort_keys=True))
PY
done
