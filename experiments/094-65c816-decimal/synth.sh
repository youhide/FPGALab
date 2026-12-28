#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${YOSYS:-yosys}" -Q -T -p "read_verilog -sv rtl/cpu816.sv; synth_intel_alm -family cyclonev -top cpu816_interrupt -nodsp; check -assert; delete t:\$scopeinfo; write_json $tmp/mapped.json" > "$tmp/synth.log" 2>&1 || { tail -100 "$tmp/synth.log"; exit 1; }
python3 - "$tmp/mapped.json" <<'PY'
import collections,json,sys
d=json.load(open(sys.argv[1]))
cells=collections.Counter(x['type'] for x in d['modules']['cpu816_interrupt']['cells'].values())
print(json.dumps({'ffs':cells['MISTRAL_FF'],'aluts':sum(v for k,v in cells.items() if k.startswith('MISTRAL_ALUT')),'mapped_cells':dict(sorted(cells.items()))},indent=2,sort_keys=True))
PY
