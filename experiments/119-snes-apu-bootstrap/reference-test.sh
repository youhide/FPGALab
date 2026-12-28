#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
core="$(realpath "$1")"
[[ -f "$core" ]]
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 generate_apu.py "$tmp/apu.hex" "$tmp/apu.sfc"
python3 reference.py "$core" "$tmp/apu.sfc" "$tmp/apu"
python3 ../118-snes-hdma/generate_hdma.py "$tmp/hdma.hex" "$tmp/hdma.sfc"
python3 ../118-snes-hdma/reference.py "$core" "$tmp/hdma.sfc" "$tmp/hdma"
CAPTURE_FILE="$tmp/apu-rtl.hex" HDMA_CAPTURE_FILE="$tmp/hdma-rtl.hex" HDMA_READ_CAPTURE_FILE="$tmp/hdma-read.hex" bash test.sh
cmp "$tmp/apu/reference.hex" "$tmp/apu-rtl.hex"
cmp "$tmp/hdma/reference.hex" "$tmp/hdma-rtl.hex"
cmp "$tmp/hdma/reference-read.hex" "$tmp/hdma-read.hex"
echo "Exact original SPC700 command responses and retained full-frame HDMA regression match independent Snes9x"
