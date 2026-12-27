#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src="$PWD"; tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
cd ../045-mister-core-adapter
source sources.sh
python3 ../013-console-integration/tests/reference.py > "$tmp/reference.txt"
replacement="$src/rtl/ext_gp_bridge.sv"
include="$(realpath ../025-mister-adapter/tests/fixture)"
if [[ -n "${MISTER_TEMPLATE_DIR:-}" ]]; then
    python3 "$src/prepare.py" "$MISTER_TEMPLATE_DIR" "$tmp/prepared"
    replacement="$tmp/prepared/rtl/fpgalab_ext_gp_bridge.sv"; include="$tmp/prepared"
fi
count=0
for i in "${!sources[@]}";do
    if [[ "${sources[i]}" == ../043-mister-extension/rtl/ext_gp_bridge.sv ]];then sources[i]="$replacement";count=$((count+1));fi
done
[[ "$count" == 1 ]]
for kind in stub actual; do
    if [[ "$kind" == actual && -z "${MISTER_TEMPLATE_DIR:-}" ]];then continue;fi
    for mode in default optional;do
        flags=(); hps=tests/hps_stub.sv
        if [[ "$kind" == actual ]];then flags=(-DACTUAL_HPS);hps="$include/sys/hps_io.sv";fi
        if [[ "$mode" == optional ]];then flags+=(-DMISTER_DUAL_SDRAM -DMISTER_FB -DMISTER_FB_PALETTE);fi
        echo "Reset-fenced full wrapper: $kind / $mode"
        "${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -I "$include" "${flags[@]}" -s emu_tb -o "$tmp/bridge" "${sources[@]}" rtl/mister_emu.sv "$hps" tests/emu_tb.sv > "$tmp/compile.log" 2>&1 || { cat "$tmp/compile.log";exit 1; }
        timeout --kill-after=2s 180s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/bridge" +reference="$tmp/reference.txt"
    done
done
