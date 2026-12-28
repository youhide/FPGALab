#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
core="$(realpath "$1")"
[[ -f "$core" ]]
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 generate_readback.py "$tmp/readback.hex" "$tmp/readback.sfc"
python3 reference.py "$core" "$tmp/readback.sfc" "$tmp"
CAPTURE_FILE="$tmp/rtl.hex" bash test.sh
cmp "$tmp/reference.hex" "$tmp/rtl.hex"
echo "Actual RTL and Snes9x readback: 34 bytes byte-for-byte identical"
