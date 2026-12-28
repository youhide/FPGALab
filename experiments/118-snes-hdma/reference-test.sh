#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
core="$(realpath "$1")"
[[ -f "$core" ]]
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 generate_hdma.py "$tmp/obj.hex" "$tmp/obj.sfc"
python3 reference.py "$core" "$tmp/obj.sfc" "$tmp"
CAPTURE_FILE="$tmp/rtl.hex" READ_CAPTURE_FILE="$tmp/rtl-read.hex" bash test.sh
cmp "$tmp/reference.hex" "$tmp/rtl.hex"
cmp "$tmp/reference-read.hex" "$tmp/rtl-read.hex"
echo "57,344 full-frame HDMA pixels and six register readback bytes byte-identical to independent Snes9x"
