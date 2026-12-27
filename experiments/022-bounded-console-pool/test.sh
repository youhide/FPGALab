#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$tmp/target}"
source ./sources.sh
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s adapter_guard_tb -o "$tmp/guard" rtl/pool_adapter.sv ../021-shared-page-pool/rtl/pooled_undo.sv ../006-streamed-checkpoints/tests/memory_model.sv tests/adapter_guard_tb.sv
timeout --kill-after=2s 20s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/guard"
python3 ../013-console-integration/tests/reference.py > "$tmp/reference.txt"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s pooled_console_tb -o "$tmp/console" "${sources[@]}" tests/pooled_console_tb.sv
timeout --kill-after=2s 60s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/console" +reference="$tmp/reference.txt" +capture="$tmp/console.ppm" +pcm="$tmp/samples.txt"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -DCONSOLE_MODULE=pooled_mailbox_console -DCHECK_POOLED -s mmio_bridge -o "$tmp/bridge" "${sources[@]}" ../018-rust-mailbox-driver/tests/mmio_bridge.sv
timeout --kill-after=2s 100s cargo run --locked --quiet --manifest-path ../019-rust-netplay/Cargo.toml -- "$tmp/bridge"
