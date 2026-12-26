#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s replay_tb -o "$tmp/replay" ../006-streamed-checkpoints/rtl/checkpoint_store.sv ../006-streamed-checkpoints/tests/memory_model.sv rtl/streamed_rollback.sv tests/word_core.sv tests/replay_tb.sv
timeout --kill-after=2s 60s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/replay"
