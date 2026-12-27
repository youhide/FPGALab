#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${YOSYS:-yosys}" -Q -T -p "read_verilog -sv ../073-65c816-instruction-foundation/rtl/cpu816.sv rtl/frame816.sv rtl/console816.sv ../009-hybrid-state/rtl/hybrid_rollback.sv ../022-bounded-console-pool/rtl/pool_adapter.sv ../021-shared-page-pool/rtl/pooled_undo.sv ../010-instruction-core/rtl/memory_arbiter.sv ../016-synthesis-baseline/rtl/console_ram.sv; synth_intel_alm -family cyclonev -top console816 -nodsp; check -assert; delete t:\$scopeinfo; write_json $tmp/mapped.json" > "$tmp/synth.log" 2>&1 || { tail -100 "$tmp/synth.log"; exit 1; }
python3 - "$tmp/mapped.json" <<'PY'
import collections,json,sys
d=json.load(open(sys.argv[1]))
cells=collections.Counter(x['type'] for x in d['modules']['console816']['cells'].values())
print(json.dumps({'ffs':cells['MISTRAL_FF'],'aluts':sum(v for k,v in cells.items() if k.startswith('MISTRAL_ALUT')),'m10k':cells['MISTRAL_M10K'],'mapped_cells':dict(sorted(cells.items()))},indent=2,sort_keys=True))
PY
