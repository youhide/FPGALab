#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s hybrid_tb -o "$tmp/hybrid" ../006-streamed-checkpoints/tests/memory_model.sv ../008-page-undo/rtl/page_undo.sv rtl/hybrid_rollback.sv tests/register_core.sv tests/hybrid_tb.sv
timeout --kill-after=2s 60s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/hybrid"
