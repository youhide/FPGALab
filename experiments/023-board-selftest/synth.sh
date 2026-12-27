#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ $# != 1 ]]; then echo "usage: bash synth.sh OUTPUT_DIR" >&2; exit 2; fi
mkdir -p "$1";out="$(realpath "$1")"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
"${YOSYS:-yosys}" -Q -T -p "read_verilog -sv rtl/board_selftest.sv ../001-frame-sync/rtl/rally.sv ../003-rollback-engine/rtl/rollback_engine.sv; synth_intel_alm -family cyclonev -top board_selftest -noiopad -noclkbuf; check -assert; tee -o $tmp/selftest.json stat -json" > "$out/selftest.log" 2>&1
cp "$tmp/selftest.json" "$out/selftest.json"
python3 - "$out/selftest.json" <<'PY'
import json,sys
d=json.load(open(sys.argv[1]))
print(json.dumps(d["design"]["num_cells_by_type"],sort_keys=True))
PY
