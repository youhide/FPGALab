#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source sources.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${YOSYS:-yosys}" -Q -T -p "read_verilog -sv ${sources[*]} rtl/diagnostic_island.sv; synth_intel_alm -family cyclonev -top diagnostic_island -nodsp; check -assert; delete t:\$scopeinfo; write_json $tmp/mapped.json" > "$tmp/synth.log" 2>&1 || { tail -100 "$tmp/synth.log"; exit 1; }
python3 - "$tmp/mapped.json" <<'PY'
import collections,json,sys
m=json.load(open(sys.argv[1]))["modules"]["diagnostic_island"]
cells=collections.Counter(c["type"] for c in m["cells"].values())
print(json.dumps({"aluts":sum(v for k,v in cells.items() if k.startswith("MISTRAL_ALUT")),
    "ffs":cells["MISTRAL_FF"],"m10k":cells["MISTRAL_M10K"],
    "mapped_cells":dict(sorted(cells.items())),"physical_qualified":False},indent=2,sort_keys=True))
PY
