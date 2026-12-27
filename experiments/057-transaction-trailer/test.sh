#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src="$PWD";emu="$(realpath ../045-mister-core-adapter)"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$tmp/target}"
cargo fmt --check;cargo test --locked --quiet
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s trailer_tb -o "$tmp/trailer" rtl/ext_gp_bridge.sv ../032-hps-gp-probe/rtl/gp_echo.sv tests/trailer_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/trailer"
cd "$emu";source sources.sh
count=0
for i in "${!sources[@]}";do
    if [[ "${sources[i]}" == ../043-mister-extension/rtl/ext_gp_bridge.sv ]];then sources[i]="$src/rtl/ext_gp_bridge.sv";count=$((count+1));fi
done
[[ "$count" == 1 ]]
flags=()
if [[ -n "${MISTER_TEMPLATE_DIR:-}" ]];then
    python3 "$src/prepare.py" "$MISTER_TEMPLATE_DIR" "$tmp/prepared"
    include="$tmp/prepared";hps="$include/sys/hps_io.sv";flags=(-DACTUAL_HPS)
    for i in "${!sources[@]}"; do
        if [[ "${sources[i]}" == "$src/rtl/ext_gp_bridge.sv" ]];then sources[i]="$tmp/prepared/rtl/fpgalab_ext_gp_bridge.sv";fi
    done
    python3 - "$tmp/prepared" <<'PY2'
import json,hashlib,sys
from pathlib import Path
p=Path(sys.argv[1]);m=json.loads((p/'FPGALAB_BUILD_MANIFEST.json').read_text())
assert m['extension_revision']=='057-transaction-trailer' and m['hardware_qualified'] is False
for n,d in m['local_sources'].items(): assert hashlib.sha256((p/n).read_bytes()).hexdigest()==d
print("PASS: v2 prepared candidate and 18 local source hashes")
PY2
    "${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -DREAL_WRAPPER -I "$include" -s trailer_tb -o "$tmp/actual-trailer" "${sources[@]}" rtl/mister_emu.sv "$hps" "$src/tests/trailer_tb.sv" > "$tmp/trailer.compile.log" 2>&1 || { cat "$tmp/trailer.compile.log";exit 1; }
    "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/actual-trailer"
else
    include="$(realpath ../025-mister-adapter/tests/fixture)";hps="tests/hps_stub.sv"
fi
if ! "${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -I "$include" "${flags[@]}" -s word_bridge -o "$tmp/bridge" "${sources[@]}" rtl/mister_emu.sv "$hps" "$emu/../048-serialized-uio/tests/serialized_bridge.sv" > "$tmp/compile.log" 2>&1;then cat "$tmp/compile.log" >&2;exit 1;fi
cd "$src";timeout --kill-after=2s 180s cargo run --locked --quiet -- "$tmp/bridge"
