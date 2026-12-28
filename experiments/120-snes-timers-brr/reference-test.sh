#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
core="$(realpath "$1")"
[[ -f "$core" ]]
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 generate_audio.py "$tmp/audio.hex" "$tmp/audio.sfc"
python3 reference.py "$core" "$tmp/audio.sfc" "$tmp"
CAPTURE_FILE="$tmp/rtl.hex" bash test.sh
cmp "$tmp/reference.hex" "$tmp/rtl.hex"
echo "Eleven original CPU/SPC timer/DSP response bytes precisely matched Snes9x; raw BRR independently verified"
