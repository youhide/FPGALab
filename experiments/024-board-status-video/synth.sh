#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ $# != 1 ]]; then echo "usage: bash synth.sh OUTPUT_DIR" >&2; exit 2; fi
mkdir -p "$1";out="$(realpath "$1")"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
cd ../023-board-selftest
"${YOSYS:-yosys}" -Q -T -p "read_verilog -sv rtl/board_selftest.sv ../001-frame-sync/rtl/rally.sv ../003-rollback-engine/rtl/rollback_engine.sv ../024-board-status-video/rtl/status_video.sv ../024-board-status-video/rtl/status_top.sv; synth_intel_alm -family cyclonev -top status_top -noiopad -noclkbuf; check -assert; tee -o $tmp/status.json stat -json" > "$out/status.log" 2>&1
cp "$tmp/status.json" "$out/status.json"
python3 - "$out/status.json" <<'PY'
import json,sys
d=json.load(open(sys.argv[1]))
print(json.dumps(d["design"]["num_cells_by_type"],sort_keys=True))
PY
