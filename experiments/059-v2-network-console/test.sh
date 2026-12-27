#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src="$PWD";emu="$(realpath ../045-mister-core-adapter)"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$tmp/target}"
feature_args=()
if [[ "${UNPACED:-0}" == 1 ]];then feature_args=(--features unpaced);fi
cargo fmt --check;cargo test --locked --quiet "${feature_args[@]}"
cd "$emu";source sources.sh
count=0
for i in "${!sources[@]}";do
    if [[ "${sources[i]}" == ../043-mister-extension/rtl/ext_gp_bridge.sv ]];then sources[i]="$emu/../057-transaction-trailer/rtl/ext_gp_bridge.sv";count=$((count+1));fi
done
[[ "$count" == 1 ]]
flags=()
if [[ -n "${MISTER_TEMPLATE_DIR:-}" ]];then
    python3 "$emu/../057-transaction-trailer/prepare.py" "$MISTER_TEMPLATE_DIR" "$tmp/prepared"
    include="$tmp/prepared";hps="$include/sys/hps_io.sv";flags=(-DACTUAL_HPS)
    for i in "${!sources[@]}"; do
        if [[ "${sources[i]}" == "$emu/../057-transaction-trailer/rtl/ext_gp_bridge.sv" ]];then sources[i]="$tmp/prepared/rtl/fpgalab_ext_gp_bridge.sv";fi
    done
    python3 - "$tmp/prepared" <<'PY2'
import json,hashlib,sys
from pathlib import Path
p=Path(sys.argv[1]);m=json.loads((p/'FPGALAB_BUILD_MANIFEST.json').read_text())
assert m['extension_revision']=='057-transaction-trailer' and m['hardware_qualified'] is False
for n,d in m['local_sources'].items(): assert hashlib.sha256((p/n).read_bytes()).hexdigest()==d
print("PASS: v2 prepared candidate and 18 local source hashes")
PY2

else
    include="$(realpath ../025-mister-adapter/tests/fixture)";hps="tests/hps_stub.sv"
fi
if ! "${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -I "$include" "${flags[@]}" -s word_bridge -o "$tmp/bridge" "${sources[@]}" rtl/mister_emu.sv "$hps" "$src/tests/network_bridge.sv" > "$tmp/compile.log" 2>&1;then cat "$tmp/compile.log" >&2;exit 1;fi
cd "$src"
if [[ $# == 0 ]];then set -- normal recovery abort;fi
for scenario in "$@";do timeout --kill-after=2s 360s cargo run --locked --quiet "${feature_args[@]}" -- "$tmp/bridge" "$scenario";done
