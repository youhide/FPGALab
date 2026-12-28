#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export PYTHONDONTWRITEBYTECODE=1
python3 ../080-vendor-build-handoff/tests/contract.py
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
source sources.sh
sim_sources=("${sources[@]}" rtl/mister_emu.sv)
include="$(realpath ../025-mister-adapter/tests/fixture)"
if [[ -n "${MISTER_TEMPLATE_DIR:-}" ]];then
    python3 build.py "$MISTER_TEMPLATE_DIR" "$tmp/prepared"
    python3 tests/prepare_check.py "$tmp/prepared" "$MISTER_TEMPLATE_DIR"
    if python3 build.py "$MISTER_TEMPLATE_DIR" "$tmp/prepared" >"$tmp/overwrite" 2>&1;then echo "overwrite accepted" >&2;exit 1;fi
    if python3 build.py "$tmp/prepared" "$tmp/rejected" >"$tmp/mismatch" 2>&1 || [[ -e "$tmp/rejected" ]];then echo "modified template accepted" >&2;exit 1;fi
    include="$tmp/prepared"
    # Elaborate the exact prepared QIP source list, not the source
    # checkout paths, including the copied Template.sv entry point.
    mapfile -t project_sources < <(awk '/SYSTEMVERILOG_FILE/{print $NF}' "$include/files.qip")
    sim_sources=()
    for f in "${project_sources[@]}";do sim_sources+=("$include/$f");done
fi
for target in stub actual;do
    if [[ "$target" == actual && -z "${MISTER_TEMPLATE_DIR:-}" ]];then continue;fi
    for mode in default optional;do
        flags=(); hps=tests/hps_stub.sv
        if [[ "$target" == actual ]];then flags+=(-DACTUAL_HPS);hps="$include/sys/hps_io.sv";fi
        if [[ "$mode" == optional ]];then flags+=(-DMISTER_DUAL_SDRAM -DMISTER_FB -DMISTER_FB_PALETTE);fi
        echo "MiSTer 65C816: $target / $mode"
        if ! "${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -I "$include" "${flags[@]}" -s emu_tb -o "$tmp/emu" "${sim_sources[@]}" "$hps" tests/emu_tb.sv > "$tmp/compile" 2>&1; then cat "$tmp/compile";exit 1;fi
        args=()
        if [[ "$mode" == default ]];then
            args+=("+capture=$tmp/$target.ppm")
        fi
        timeout --kill-after=2s 180s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/emu" "${args[@]}"
        if [[ "$mode" == default ]];then
            python3 tests/screen_check.py "$tmp/$target.ppm"
            if [[ -n "${CAPTURE_DIR:-}" ]];then
                python3 - "$tmp/$target.ppm" "$CAPTURE_DIR/$target.png" <<'PY'
from PIL import Image
import sys
Image.open(sys.argv[1]).save(sys.argv[2])
PY
            fi
        fi
    done
done
