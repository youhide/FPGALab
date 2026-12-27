#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src="$PWD";tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
python3 ../013-console-integration/tests/reference.py > "$tmp/reference.txt"
source ./sources.sh
if [[ -n "${MISTER_TEMPLATE_DIR:-}" ]];then
    python3 prepare.py "$MISTER_TEMPLATE_DIR" "$tmp/prepared"
    python3 - "$tmp/prepared" <<'PY2'
import json,hashlib,sys,re
from pathlib import Path
p=Path(sys.argv[1]);m=json.loads((p/'FPGALAB_BUILD_MANIFEST.json').read_text())
assert m['hardware_qualified'] is False and not (p/'output_files').exists()
for n,h in m['local_sources'].items():assert hashlib.sha256((p/n).read_bytes()).hexdigest()==h
wrapper=(p/'Template.sv').read_text()
used=set(re.findall(r'\.(\w+)\(',wrapper.split('framework_io(',1)[1].split(');',1)[0]))
header=(p/'sys/hps_io.sv').read_text().split('module hps_io',1)[1].split(');',1)[0]
ports=set(re.findall(r'(?:input|output|inout)\s+(?:reg\s+)?(?:\[[^]]+\]\s+)?(\w+)',header))
assert used<=ports,sorted(used-ports)
text=(p/'sys/hps_io.sv').read_text()
for required in ('assign EXT_BUS[31:16] = HPS_BUS[31:16];','assign EXT_BUS[35:33] = HPS_BUS[35:33];','EXT_BUS[32] ? EXT_BUS[15:0]'):
    assert required in text
for constant in re.findall(r"'h([0-9a-fx?]+)",text,re.I):
    if len(constant)>4:continue
    pattern=constant.lower().rjust(4,'0')
    for command in (0xf6a0,0xf6a1,0xf6a2):
        word=f"{command:04x}"
        assert not all(a in ('x','?') or a==b for a,b in zip(pattern,word)),(constant,word)
print("PASS: pinned extension wiring and command-prefix collision scan")
print(f"PASS: {len(m['local_sources'])} original source hashes, {len(used)} named HPS ports in pinned declaration")
PY2
    if python3 prepare.py "$MISTER_TEMPLATE_DIR" "$tmp/prepared" >/dev/null 2>&1;then echo "overwrite accepted" >&2;exit 1;fi
    if python3 prepare.py "$tmp/prepared" "$tmp/rejected" >/dev/null 2>&1 || [[ -e "$tmp/rejected" ]];then echo "modified template accepted" >&2;exit 1;fi
    include="$tmp/prepared"
else
    include="$(realpath ../025-mister-adapter/tests/fixture)"
fi
for mode in default optional;do
    flags=()
    if [[ "$mode" == optional ]];then flags=(-DMISTER_DUAL_SDRAM -DMISTER_FB -DMISTER_FB_PALETTE);fi
    "${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -I "$include" "${flags[@]}" -s emu_tb -o "$tmp/emu" "${sources[@]}" rtl/mister_emu.sv tests/hps_stub.sv tests/emu_tb.sv
    timeout --kill-after=2s 120s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/emu" +reference="$tmp/reference.txt"
done
# When the exact upstream template is supplied, execute its actual hps_io
# implementation as well, not merely the behavioral stand-in.
if [[ -n "${MISTER_TEMPLATE_DIR:-}" ]];then
    for mode in default optional;do
        flags=(-DACTUAL_HPS)
        if [[ "$mode" == optional ]];then flags+=(-DMISTER_DUAL_SDRAM -DMISTER_FB -DMISTER_FB_PALETTE);fi
        echo "Actual pinned hps_io: $mode"
        if ! "${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -I "$include" "${flags[@]}" -s emu_tb -o "$tmp/actual" "${sources[@]}" rtl/mister_emu.sv "$include/sys/hps_io.sv" tests/emu_tb.sv > "$tmp/actual.compile.log" 2>&1;then cat "$tmp/actual.compile.log" >&2;exit 1;fi
        timeout --kill-after=2s 180s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/actual" +reference="$tmp/reference.txt"
    done
fi
