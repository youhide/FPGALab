#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")";tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
for kind in legacy reduced;do
    file=rtl/pcm_pacer.sv;[[ "$kind" != legacy ]] || file=../044-audio-pacer/rtl/pcm_pacer.sv
    "${YOSYS:-yosys}" -Q -T -p "read_verilog -sv $file; synth_intel_alm -family cyclonev -top pcm_pacer -nodsp; check -assert; delete t:\$scopeinfo; write_json $tmp/$kind.json" > "$tmp/$kind.log" 2>&1
done
python3 - "$tmp" <<'PY'
import collections,json,pathlib,sys
root=pathlib.Path(sys.argv[1]);out={}
for name in ('legacy','reduced'):
 d=json.loads((root/(name+'.json')).read_text())
 cells=collections.Counter(x['type'] for x in d['modules']['pcm_pacer']['cells'].values())
 out[name]={'ffs':cells['MISTRAL_FF'],'aluts':sum(v for k,v in cells.items() if k.startswith('MISTRAL_ALUT')),'mapped_cells':dict(sorted(cells.items()))}
print(json.dumps(out,indent=2,sort_keys=True))
PY
