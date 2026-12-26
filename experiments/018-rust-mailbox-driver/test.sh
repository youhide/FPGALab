#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$tmp/target}"
cargo fmt --check
cargo test --locked
# The source list is relative to an experiment directory.
source ../017-host-mailbox/sources.sh
for i in "${!sources[@]}"; do
    if [[ "${sources[i]}" == rtl/* ]]; then sources[i]="../017-host-mailbox/${sources[i]}"; fi
done
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s mmio_bridge -o "$tmp/bridge" "${sources[@]}" tests/mmio_bridge.sv
timeout --kill-after=2s 90s cargo run --locked --quiet -- "$tmp/bridge"
