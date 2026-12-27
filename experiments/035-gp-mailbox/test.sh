#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s gp_mailbox_tb -o "$tmp/test" rtl/gp_mailbox.sv tests/gp_mailbox_tb.sv
timeout --kill-after=2s 30s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/test"
src="$PWD"; cpu="$(realpath ../030-pipelined-cpu)"
cd ../022-bounded-console-pool
source ./sources.sh
replaced=0
for i in "${!sources[@]}"; do
    if [[ "${sources[i]}" == ../010-instruction-core/rtl/tiny_cpu.sv ]]; then sources[i]="$cpu/rtl/tiny_cpu.sv"; replaced=$((replaced+1)); fi
done
[[ "$replaced" == 1 ]] || exit 2
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$tmp/target}"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -DCONSOLE_MODULE=pooled_mailbox_console -DCHECK_POOLED -s mmio_bridge -o "$tmp/bridge" "${sources[@]}" "$src/rtl/gp_mailbox.sv" "$src/tests/mmio_bridge.sv"
timeout --kill-after=2s 120s cargo run --locked --quiet --manifest-path ../019-rust-netplay/Cargo.toml -- "$tmp/bridge"
