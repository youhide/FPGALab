#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
core="$(realpath "$1")"
[[ -f "$core" ]]
out="$(realpath -m "${2:-reference-captures}")"
mkdir -p "$out"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 generate_game.py "$tmp/game.hex" "$tmp/game.sfc"
python3 reference.py "$core" "$tmp/game.sfc" "$out/snes9x"
python3 play.py --moves RRDL --output "$out/rtl"
python3 compare_reference.py "$out/rtl" "$out/snes9x"
