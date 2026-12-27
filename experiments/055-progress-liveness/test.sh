#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src="$PWD"; cpu="$(realpath ../030-pipelined-cpu)"; gp="$(realpath ../035-gp-mailbox)"; drv="$(realpath ../037-rust-gp-driver)"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$tmp/target}"
cargo fmt --check
if [[ -z "${FPGALAB_NEGATIVE_REPLAY_TEST:-}" ]]; then cargo test --locked --quiet; fi
cd ../022-bounded-console-pool
source ./sources.sh
replaced=0
for i in "${!sources[@]}"; do
    if [[ "${sources[i]}" == ../010-instruction-core/rtl/tiny_cpu.sv ]]; then sources[i]="$cpu/rtl/tiny_cpu.sv"; replaced=$((replaced+1)); fi
done
[[ "$replaced" == 1 ]] || exit 2
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s gp_port_bridge -o "$tmp/bridge" "${sources[@]}" "$gp/rtl/gp_mailbox.sv" "$drv/tests/gp_port_bridge.sv"
cd "$src"
if [[ $# == 0 ]]; then set -- normal recovery abort; fi
for scenario in "$@"; do
    timeout --kill-after=2s 120s cargo run --locked --quiet -- "$tmp/bridge" "$scenario"
done
