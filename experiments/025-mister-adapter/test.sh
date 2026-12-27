#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
base="$(pwd)"
if [[ -n "${MISTER_TEMPLATE_DIR:-}" ]]; then
    python3 prepare.py "$MISTER_TEMPLATE_DIR" "$tmp/prepared"
    python3 - "$tmp/prepared" <<'PY'
import json,hashlib,sys
from pathlib import Path
p=Path(sys.argv[1]);m=json.loads((p/'FPGALAB_BUILD_MANIFEST.json').read_text())
assert m['status']=='prepared only; not compiled with Quartus or programmed'
for name,digest in m['local_sources'].items():
    assert hashlib.sha256((p/name).read_bytes()).hexdigest()==digest
assert not (p/'output_files').exists()
print("PASS: external template copy and all six original lab source hashes")
PY
    if python3 prepare.py "$MISTER_TEMPLATE_DIR" "$tmp/prepared" > "$tmp/overwrite.log" 2>&1; then
        echo "existing project was not refused" >&2; exit 1
    fi
    # The prepared copy is intentionally different from the pinned template.
    # Verify that mismatched sources cannot create even a partial output.
    if python3 prepare.py "$tmp/prepared" "$tmp/rejected" > "$tmp/mismatch.log" 2>&1 || [[ -e "$tmp/rejected" ]]; then
        echo "modified template was not refused atomically" >&2; exit 1
    fi
    python3 - "$tmp/prepared" <<'PY'
import sys,re
from pathlib import Path
p=Path(sys.argv[1])
wrapper=(p/'Template.sv').read_text()
used=set(re.findall(r'\.(\w+)\(',wrapper.split('framework_io(',1)[1].split(');',1)[0]))
header=(p/'sys/hps_io.sv').read_text().split('module hps_io',1)[1].split(');',1)[0]
ports=set(re.findall(r'(?:input|output|inout)\s+(?:reg\s+)?(?:\[[^]]+\]\s+)?(\w+)',header))
assert used<=ports, sorted(used-ports)
print(f"PASS: {len(used)} named HPS ports exist in pinned upstream declaration; overwrite and modified template refused")
PY
    include="$tmp/prepared"
else
    include="$base/tests/fixture"
fi
for mode in default optional; do
    flags=()
    if [[ "$mode" == optional ]]; then flags=(-DMISTER_DUAL_SDRAM -DMISTER_FB -DMISTER_FB_PALETTE); fi
    echo "Adapter interface: $mode"
    "${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -I "$include" "${flags[@]}" -s adapter_tb -o "$tmp/adapter" rtl/mister_emu.sv tests/hps_stub.sv tests/adapter_tb.sv ../024-board-status-video/rtl/status_video.sv ../023-board-selftest/rtl/board_selftest.sv ../001-frame-sync/rtl/rally.sv ../003-rollback-engine/rtl/rollback_engine.sv
    (
      cd ../023-board-selftest
      timeout --kill-after=2s 30s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/adapter"
    )
done
