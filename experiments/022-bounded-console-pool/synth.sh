#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source ./sources.sh
if [[ $# != 1 ]]; then echo "usage: bash synth.sh OUTPUT_DIR" >&2; exit 2; fi
mkdir -p "$1";out="$(realpath "$1")"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
for top in pooled_console_top pooled_mailbox_console;do
    "${YOSYS:-yosys}" -Q -T -p "read_verilog -sv ${sources[*]}; synth_intel_alm -family cyclonev -top $top -noiopad -noclkbuf; check -assert; tee -o $tmp/$top.json stat -json" > "$out/$top.log" 2>&1
    cp "$tmp/$top.json" "$out/$top.json"
    python3 - "$top" "$out/$top.json" <<'PY'
import json,sys
d=json.load(open(sys.argv[2]))
print(sys.argv[1],json.dumps(d["design"]["num_cells_by_type"],sort_keys=True))
PY
done
