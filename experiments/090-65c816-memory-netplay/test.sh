#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source sources.sh
python3 tests/decode.py
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/test" "${sources[@]}" tests/tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/test"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s network_tb -o "$tmp/console" "${sources[@]}" tests/network_tb.sv
{
    printf '#!/usr/bin/env bash\nexec '
    printf '%q ' "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/console"
    printf '\n'
} > "$tmp/run"
chmod +x "$tmp/run"
timeout --kill-after=3s 150s python3 -B tests/network.py "$tmp/run"
