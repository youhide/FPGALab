#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
corpus="${1:-$tmp}"
if [[ $# -eq 0 ]];then
    base=https://raw.githubusercontent.com/SingleStepTests/65816/307c63f5673c8c6b861c52f71ddb89212a227480/v1
    for file in 44.e.json 44.n.json 54.e.json 54.n.json ab.e.json;do
        curl -fsSL --max-time 120 "$base/$file" -o "$tmp/$file"
    done
fi
python3 tests/block_corpus.py "$corpus" > "$tmp/moves"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s block_tb -o "$tmp/block" rtl/cpu816.sv tests/block_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/block" "+vectors=$tmp/moves"
python3 tests/corpus.py "$corpus" > "$tmp/vectors"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/tb" rtl/cpu816.sv tests/tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/tb" "+vectors=$tmp/vectors" +count=10000
