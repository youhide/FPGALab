#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$tmp/target}"
cargo fmt --check
cargo test --locked
source ../017-host-mailbox/sources.sh
for i in "${!sources[@]}"; do
    if [[ "${sources[i]}" == rtl/* ]]; then sources[i]="../017-host-mailbox/${sources[i]}"; fi
done
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s mmio_bridge -o "$tmp/bridge" "${sources[@]}" ../018-rust-mailbox-driver/tests/mmio_bridge.sv
for scenario in recovery abort; do
    echo "=== $scenario ==="
    CAPTURE_PATH="${CAPTURE_DIR:-$tmp}/$scenario.ppm" timeout --kill-after=2s 100s cargo run --locked --quiet -- "$tmp/bridge" "$scenario"
done
