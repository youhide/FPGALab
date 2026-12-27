#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src="$PWD"; prev="$(realpath ../029-console-selftest)"; cpu="$(realpath ../030-pipelined-cpu)"; seq="$(realpath ../031-registered-command)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 "$prev/tests/generate_oracle.py" "$tmp/oracle.svh"
cmp "$prev/rtl/oracle.svh" "$tmp/oracle.svh"
python3 ../013-console-integration/tests/reference.py > "$tmp/reference.txt"
capture="${CAPTURE_PATH:-$tmp/pixels.txt}"
cd ../022-bounded-console-pool
source ./sources.sh
replaced=0; replace_ctrl=0
for i in "${!sources[@]}"; do
    if [[ "${sources[i]}" == ../010-instruction-core/rtl/tiny_cpu.sv ]]; then sources[i]="$cpu/rtl/tiny_cpu.sv"; replaced=$((replaced+1)); fi
    if [[ "${sources[i]}" == ../009-hybrid-state/rtl/hybrid_rollback.sv ]]; then sources[i]="$src/rtl/hybrid_rollback.sv"; replace_ctrl=$((replace_ctrl+1)); fi
done
[[ "$replace_ctrl" == 1 ]] || { echo "expected exactly one controller source replacement" >&2; exit 2; }
[[ "$replaced" == 1 ]] || { echo "expected exactly one CPU source replacement" >&2; exit 2; }
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -I "$prev/rtl" -s console_selftest_tb -s command_boundary_monitor -o "$tmp/selftest" "${sources[@]}" "$seq/rtl/console_selftest.sv" "$prev/rtl/console_probe.sv" "$prev/tests/console_selftest_tb.sv" "$seq/tests/command_boundary_monitor.sv"
timeout --kill-after=2s 120s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/selftest" +reference="$tmp/reference.txt" +capture="$capture"

# Original 128-bit host/core and incremental memory test.
cd ../009-hybrid-state
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s hybrid_tb -o "$tmp/hybrid" ../006-streamed-checkpoints/tests/memory_model.sv ../008-page-undo/rtl/page_undo.sv "$src/rtl/hybrid_rollback.sv" tests/register_core.sv tests/hybrid_tb.sv
timeout --kill-after=2s 60s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/hybrid"
cd ../022-bounded-console-pool
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$tmp/target}"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -DCONSOLE_MODULE=pooled_mailbox_console -DCHECK_POOLED -s mmio_bridge -o "$tmp/bridge" "${sources[@]}" ../018-rust-mailbox-driver/tests/mmio_bridge.sv
timeout --kill-after=2s 100s cargo run --locked --quiet --manifest-path ../019-rust-netplay/Cargo.toml -- "$tmp/bridge"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s restore_fault_tb -o "$tmp/fault" "$src/rtl/hybrid_rollback.sv" "$src/tests/restore_fault_tb.sv"
timeout --kill-after=2s 30s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/fault"
