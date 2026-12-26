#!/usr/bin/env bash
# Yosys synthesis-only target. No Quartus, placement, routing, or board pinout.
set -euo pipefail
cd "$(dirname "$0")"
source ./sources.sh
if [[ $# -lt 1 || $# -gt 2 ]]; then echo "usage: bash synth.sh OUTPUT_DIR [dual|shared|all]" >&2; exit 2; fi
mkdir -p "$1"
out="$(realpath "$1")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
case "${2:-all}" in
  dual) modes=(dual);;
  shared) modes=(shared);;
  all) modes=(dual shared);;
  *) echo "invalid mode" >&2; exit 2;;
esac
for mode in "${modes[@]}"; do
  shared=0
  if [[ "$mode" == shared ]]; then shared=1; fi
  echo "Mapping console ($mode) to Cyclone V primitives"
  "${YOSYS:-yosys}" -Q -T -p "read_verilog -sv ${sources[*]}; chparam -set VIDEO_SHARED_CLOCK $shared console_top; synth_intel_alm -family cyclonev -top console_top -noiopad -noclkbuf; check -assert; tee -o $tmp/$mode.json stat -json" > "$out/$mode.log" 2>&1
  cp "$tmp/$mode.json" "$out/$mode.json"
  python3 - "$out/$mode.json" <<'PY'
import json, sys
d=json.load(open(sys.argv[1]))
print(json.dumps(d["design"]["num_cells_by_type"],sort_keys=True))
PY
done
