#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
corpus="${1:-$tmp}"
if [[ $# -eq 0 ]];then
    base=https://raw.githubusercontent.com/SingleStepTests/65816/307c63f5673c8c6b861c52f71ddb89212a227480/v1
    for file in 69.e.json 69.n.json e9.e.json e9.n.json;do
        curl -fsSL --max-time 120 "$base/$file" -o "$tmp/$file"
    done
fi
python3 ../094-65c816-decimal/tests/corpus.py "$corpus" > "$tmp/vectors"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/tb" rtl/cpu816.sv ../097-65c816-block-widths/tests/tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/tb" "+vectors=$tmp/vectors" +count=40000
