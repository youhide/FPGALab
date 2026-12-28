#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
core="$(realpath "$1")"
[[ -f "$core" ]]
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 generate_autojoy.py "$tmp/joy.hex" "$tmp/joy.sfc"
python3 reference.py "$core" "$tmp/joy.sfc" "$tmp"
CAPTURE_FILE="$tmp/rtl.hex" bash test.sh
cmp "$tmp/reference.hex" "$tmp/rtl.hex"
echo "Actual RTL and Snes9x controller result: 16 bytes byte-for-byte identical"
