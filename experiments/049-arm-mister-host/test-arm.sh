#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src="$PWD";emu="$(realpath ../045-mister-core-adapter)"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="$tmp/target"
target=armv7-unknown-linux-musleabihf
qemu="${QEMU_ARM:-qemu-arm}"
export CARGO_TARGET_ARMV7_UNKNOWN_LINUX_MUSLEABIHF_LINKER=rust-lld
export RUSTFLAGS="-C link-self-contained=yes -C target-feature=+crt-static"
"$qemu" --version
for study in 046-rust-mister-port 047-paced-mailbox 048-serialized-uio;do
    cargo test --manifest-path "../$study/Cargo.toml" --locked --release --lib --target "$target" --no-run --message-format=json > "$tmp/tests.jsonl"
    binary="$(python3 - "$tmp/tests.jsonl" <<'PY'
import json,sys
paths=[j['executable'] for line in open(sys.argv[1]) if (j:=json.loads(line)).get('reason')=='compiler-artifact' and j.get('profile',{}).get('test') and j.get('executable')]
assert len(paths)==1
print(paths[0])
PY
)"
    file "$binary";timeout --kill-after=2s 30s "$qemu" -cpu cortex-a9 "$binary"
done
for study in 047-paced-mailbox 048-serialized-uio;do
    cargo build --manifest-path "../$study/Cargo.toml" --locked --release --target "$target"
done
cd "$emu";source sources.sh
flags=()
if [[ -n "${MISTER_TEMPLATE_DIR:-}" ]];then
    python3 prepare.py "$MISTER_TEMPLATE_DIR" "$tmp/prepared"
    include="$tmp/prepared";hps="$include/sys/hps_io.sv";flags=(-DACTUAL_HPS)
else
    include="$(realpath ../025-mister-adapter/tests/fixture)";hps="tests/hps_stub.sv"
fi
for spec in "047-paced-mailbox:../046-rust-mister-port/tests/word_bridge.sv" "048-serialized-uio:../048-serialized-uio/tests/serialized_bridge.sv";do
    study="${spec%%:*}";bridge="${spec#*:}";bin="${study:4}"
    if ! "${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -I "$include" "${flags[@]}" -s word_bridge -o "$tmp/bridge" "${sources[@]}" rtl/mister_emu.sv "$hps" "$bridge" > "$tmp/compile.log" 2>&1;then cat "$tmp/compile.log" >&2;exit 1;fi
    file "$CARGO_TARGET_DIR/$target/release/$bin"
    timeout --kill-after=2s 180s "$qemu" -cpu cortex-a9 "$CARGO_TARGET_DIR/$target/release/$bin" "$tmp/bridge"
done
