#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src="$PWD";emu="$(realpath ../045-mister-core-adapter)"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$tmp/target}"
target=armv7-unknown-linux-musleabihf
qemu="${QEMU_ARM:-qemu-arm}"
export CARGO_TARGET_ARMV7_UNKNOWN_LINUX_MUSLEABIHF_LINKER=rust-lld
export RUSTFLAGS="-C link-self-contained=yes -C target-feature=+crt-static"
"$qemu" --version
cargo fmt --check
cargo build --locked --release --target "$target"
file "$CARGO_TARGET_DIR/$target/release/owner-epoch"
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
if ! "${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -I "$include" "${flags[@]}" -s word_bridge -o "$tmp/bridge" "${sources[@]}" rtl/mister_emu.sv "$hps" "$src/tests/reset_bridge.sv" > "$tmp/compile.log" 2>&1;then cat "$tmp/compile.log" >&2;exit 1;fi
cd "$src";timeout --kill-after=2s 180s "$qemu" -cpu cortex-a9 "$CARGO_TARGET_DIR/$target/release/owner-epoch" "$tmp/bridge"
