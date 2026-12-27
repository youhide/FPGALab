#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src="$PWD"; tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
compile() { "${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s reset_fence_tb -o "$tmp/probe" "$@" "$src/tests/reset_fence_tb.sv"; }
run() { timeout --kill-after=2s 30s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/probe"; }
compile ../043-mister-extension/rtl/ext_gp_bridge.sv ../032-hps-gp-probe/rtl/gp_echo.sv
if run > "$tmp/legacy.log" 2>&1; then echo "legacy failure did not reproduce" >&2; exit 1; fi
grep -F "reset-held frame reinterpreted" "$tmp/legacy.log"
compile rtl/ext_gp_bridge.sv ../032-hps-gp-probe/rtl/gp_echo.sv
run
# Retain the prior 256-operation idempotence test against the new module.
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s ext_gp_tb -o "$tmp/bridge" rtl/ext_gp_bridge.sv ../032-hps-gp-probe/rtl/gp_echo.sv ../043-mister-extension/tests/ext_gp_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/bridge"
if [[ -n "${MISTER_TEMPLATE_DIR:-}" ]]; then
    cd ../045-mister-core-adapter
    python3 "$src/prepare.py" "$MISTER_TEMPLATE_DIR" "$tmp/prepared"
    python3 - "$tmp/prepared" <<'PY2'
import hashlib,json,sys
from pathlib import Path
p=Path(sys.argv[1]);m=json.loads((p/'FPGALAB_BUILD_MANIFEST.json').read_text())
assert m['hardware_qualified'] is False and m['extension_revision']=='056-reset-fenced-extension'
for n,d in m['local_sources'].items(): assert hashlib.sha256((p/n).read_bytes()).hexdigest()==d
assert not (p/'output_files').exists()
print("PASS: reset-fenced candidate manifest and all 18 local source hashes")
PY2
    source sources.sh
    count=0
    for i in "${!sources[@]}";do
        if [[ "${sources[i]}" == ../043-mister-extension/rtl/ext_gp_bridge.sv ]];then sources[i]="$tmp/prepared/rtl/fpgalab_ext_gp_bridge.sv";count=$((count+1));fi
    done
    [[ "$count" == 1 ]]
    compile -DREAL_WRAPPER -I "$tmp/prepared" "${sources[@]}" rtl/mister_emu.sv "$tmp/prepared/sys/hps_io.sv" > "$tmp/compile.log" 2>&1 || { cat "$tmp/compile.log";exit 1; }
    run
fi
