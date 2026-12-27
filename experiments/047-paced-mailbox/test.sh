#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src="$PWD";emu="$(realpath ../045-mister-core-adapter)"; drv="$(realpath ../046-rust-mister-port)"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$tmp/target}"
cargo fmt --check;cargo test --locked --quiet
cd "$emu";source sources.sh
flags=()
if [[ -n "${MISTER_TEMPLATE_DIR:-}" ]];then
    python3 prepare.py "$MISTER_TEMPLATE_DIR" "$tmp/prepared"
    include="$tmp/prepared";hps="$include/sys/hps_io.sv";flags=(-DACTUAL_HPS)
else
    include="$(realpath ../025-mister-adapter/tests/fixture)";hps="tests/hps_stub.sv"
fi
if ! "${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -I "$include" "${flags[@]}" -s word_bridge -o "$tmp/bridge" "${sources[@]}" rtl/mister_emu.sv "$hps" "$drv/tests/word_bridge.sv" > "$tmp/compile.log" 2>&1;then cat "$tmp/compile.log" >&2;exit 1;fi
cd "$src"
timeout --kill-after=2s 180s cargo run --locked --quiet -- "$tmp/bridge"
