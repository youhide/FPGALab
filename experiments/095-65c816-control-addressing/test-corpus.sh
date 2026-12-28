#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
corpus="${1:-$tmp}"
if [[ $# -eq 0 ]];then
    base=https://raw.githubusercontent.com/SingleStepTests/65816/307c63f5673c8c6b861c52f71ddb89212a227480/v1
    for file in 22.e.json 6b.e.json 6c.e.json 6c.n.json 7c.e.json 7c.n.json dc.e.json dc.n.json fc.e.json fc.n.json;do
        curl -fsSL --max-time 120 "$base/$file" -o "$tmp/$file"
    done
fi
python3 tests/corpus.py "$corpus" > "$tmp/vectors"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/tb" rtl/cpu816.sv tests/tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/tb" "+vectors=$tmp/vectors" +count=100000
