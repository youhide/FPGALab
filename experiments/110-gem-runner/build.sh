#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source sources.sh
out="$1"
mkdir -p "$out"
python3 generate_game.py "$out/game.hex"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s game_tb -o "$out/game" "${sources[@]}" tests/game_tb.sv > "$out/compile.log" 2>&1 || { cat "$out/compile.log"; exit 1; }
