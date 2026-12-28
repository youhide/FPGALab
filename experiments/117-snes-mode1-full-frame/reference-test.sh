#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
core="$(realpath "$1")"
[[ -f "$core" ]]
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
for p in 0 1; do
  python3 generate_frame.py "$tmp/obj.hex" "$tmp/obj.sfc" "$p"
  python3 reference.py "$core" "$tmp/obj.sfc" "$tmp"
  PRIORITY="$p" CAPTURE_FILE="$tmp/rtl.hex" READ_CAPTURE_FILE="$tmp/rtl-read.hex" bash test.sh
  cmp "$tmp/reference.hex" "$tmp/rtl.hex"
  cmp "$tmp/reference-read.hex" "$tmp/rtl-read.hex"
  echo "BG3 priority $p: 57,344 full-frame pixels and 10 readback bytes identical to Snes9x"
done
