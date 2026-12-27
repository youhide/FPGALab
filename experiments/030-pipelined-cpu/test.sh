#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src="$PWD"; prev="$(realpath ../029-console-selftest)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 "$prev/tests/generate_oracle.py" "$tmp/oracle.svh"
cmp "$prev/rtl/oracle.svh" "$tmp/oracle.svh"
python3 ../013-console-integration/tests/reference.py > "$tmp/reference.txt"
capture="${CAPTURE_PATH:-$tmp/pixels.txt}"
cd ../022-bounded-console-pool
source ./sources.sh
replaced=0
for i in "${!sources[@]}"; do
    if [[ "${sources[i]}" == ../010-instruction-core/rtl/tiny_cpu.sv ]]; then sources[i]="$src/rtl/tiny_cpu.sv"; replaced=$((replaced+1)); fi
done
[[ "$replaced" == 1 ]] || { echo "expected exactly one CPU source replacement" >&2; exit 2; }
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -I "$prev/rtl" -s console_selftest_tb -o "$tmp/selftest" "${sources[@]}" "$prev/rtl/console_selftest.sv" "$prev/rtl/console_probe.sv" "$prev/tests/console_selftest_tb.sv"
timeout --kill-after=2s 120s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/selftest" +reference="$tmp/reference.txt" +capture="$capture"

# Exercise the independent Rust instruction oracle on the same replacement.
cd ../010-instruction-core
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$tmp/target}"
cargo run --locked --quiet > "$tmp/vectors.txt"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s cpu_tb -o "$tmp/cpu" ../006-streamed-checkpoints/tests/memory_model.sv ../008-page-undo/rtl/page_undo.sv ../009-hybrid-state/rtl/hybrid_rollback.sv "$src/rtl/tiny_cpu.sv" rtl/memory_arbiter.sv tests/cpu_tb.sv
timeout --kill-after=2s 60s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/cpu" +vectors="$tmp/vectors.txt"
cd ../022-bounded-console-pool
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -DCONSOLE_MODULE=pooled_mailbox_console -DCHECK_POOLED -s mmio_bridge -o "$tmp/bridge" "${sources[@]}" ../018-rust-mailbox-driver/tests/mmio_bridge.sv
timeout --kill-after=2s 100s cargo run --locked --quiet --manifest-path ../019-rust-netplay/Cargo.toml -- "$tmp/bridge"
