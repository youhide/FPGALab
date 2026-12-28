#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
core="$(realpath "$1")"
[[ -f "$core" ]]
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
for mode in 0 1; do
  python3 generate_layers.py "$tmp/obj.hex" "$tmp/obj.sfc" "$mode"
  python3 reference.py "$core" "$tmp/obj.sfc" "$tmp"
  MODE="$mode" CAPTURE_FILE="$tmp/rtl.hex" READ_CAPTURE_FILE="$tmp/rtl-read.hex" bash test.sh
  cmp "$tmp/reference.hex" "$tmp/rtl.hex"
  cmp "$tmp/reference-read.hex" "$tmp/rtl-read.hex"
  echo "Mode $mode: independent Snes9x readback and 16,384 actual crop pixels byte-identical"
done
