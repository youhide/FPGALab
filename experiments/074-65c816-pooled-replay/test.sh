#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/tb" \
 ../073-65c816-instruction-foundation/rtl/cpu816.sv rtl/*.sv \
 ../009-hybrid-state/rtl/hybrid_rollback.sv ../022-bounded-console-pool/rtl/pool_adapter.sv \
 ../021-shared-page-pool/rtl/pooled_undo.sv ../010-instruction-core/rtl/memory_arbiter.sv \
 ../016-synthesis-baseline/rtl/console_ram.sv tests/tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/tb"
