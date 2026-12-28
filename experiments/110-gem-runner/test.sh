#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
bash build.sh "$tmp"
out="${CAPTURE_DIR:-$tmp}"
mkdir -p "$out"
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/game" "+rom=$tmp/game.hex" "+capture_dir=$out"
python3 verify_capture.py "$tmp/game.hex" "$out" "$out"
