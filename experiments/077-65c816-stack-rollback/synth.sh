#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source sources.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${YOSYS:-yosys}" -Q -T -p "read_verilog -sv ${sources[*]}; synth_intel_alm -family cyclonev -top console816 -nodsp; check -assert; delete t:\$scopeinfo; write_json $tmp/mapped.json" > "$tmp/synth.log" 2>&1 || { tail -100 "$tmp/synth.log"; exit 1; }
python3 - "$tmp/mapped.json" <<'PY'
import collections,json,sys
d=json.load(open(sys.argv[1]))
cells=collections.Counter(x['type'] for x in d['modules']['console816']['cells'].values())
print(json.dumps({'ffs':cells['MISTRAL_FF'],'aluts':sum(v for k,v in cells.items() if k.startswith('MISTRAL_ALUT')),'m10k':cells['MISTRAL_M10K'],'mapped_cells':dict(sorted(cells.items()))},indent=2,sort_keys=True))
PY
