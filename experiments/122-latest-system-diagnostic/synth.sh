#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source sources.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 ../121-snes-live-voice/generate_voice.py "$tmp/voice.hex"
for i in "${!sources[@]}"; do sources[$i]="$(realpath "${sources[$i]}")"; done
cd "$tmp"
"${YOSYS:-yosys}" -Q -T -p "read_verilog -sv ${sources[*]}; synth_intel_alm -family cyclonev -top snes_latest_diagnostic -noiopad -noclkbuf; check -assert; delete t:\$scopeinfo; tee -o $tmp/stats.json stat -json" >"$tmp/synth.log" 2>&1 || { tail -100 "$tmp/synth.log"; exit 1; }
python3 - "$tmp/stats.json" <<'PY'
import json,sys
j=json.load(open(sys.argv[1]))
m=j["modules"]["\\snes_latest_diagnostic"];cells=m["num_cells_by_type"]
print(json.dumps({"aluts":sum(v for k,v in cells.items() if k.startswith("MISTRAL_ALUT")),
 "ffs":cells.get("MISTRAL_FF",0),"m10k":cells.get("MISTRAL_M10K",0),
 "mlab_primitives":cells.get("MISTRAL_MLAB",0),
 "dsp":sum(v for k,v in cells.items() if k.startswith("MISTRAL_MUL")),
 "mapped_cells":dict(sorted(cells.items())),"physical_qualified":False},indent=2,sort_keys=True))
PY
