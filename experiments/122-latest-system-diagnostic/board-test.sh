#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${MISTER_TEMPLATE_DIR:?Set MISTER_TEMPLATE_DIR to the separately obtained pinned official template}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 build.py "$MISTER_TEMPLATE_DIR" "$tmp/prepared"
if python3 build.py "$MISTER_TEMPLATE_DIR" "$tmp/prepared" >"$tmp/overwrite" 2>&1;then echo "overwrite accepted" >&2;exit 1;fi
if python3 build.py "$tmp/prepared" "$tmp/rejected" >"$tmp/mismatch" 2>&1 || [[ -e "$tmp/rejected" ]];then echo "modified framework accepted" >&2;exit 1;fi
tb="$(realpath tests/board_tb.sv)"
project="$tmp/prepared"
cd "$project"
mapfile -t sources < <(awk '/SYSTEMVERILOG_FILE/{print $NF}' files.qip)
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -I "$project" -s board_tb -o "$tmp/board" "${sources[@]}" sys/hps_io.sv "$tb"
# Compile optional interfaces too; normal actual-HPS build is exercised.
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -I "$project" -DMISTER_DUAL_SDRAM -DMISTER_FB -DMISTER_FB_PALETTE -s board_tb -o "$tmp/optional" "${sources[@]}" sys/hps_io.sv "$tb"
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/board" "+capture=$tmp/screen.ppm"
if [[ -n "${CAPTURE_FILE:-}" ]];then python3 - "$tmp/screen.ppm" "$CAPTURE_FILE" <<'PY'
from PIL import Image
import sys
Image.open(sys.argv[1]).save(sys.argv[2])
PY
fi
