#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
core="$(realpath "$1")"
[[ -f "$core" ]]
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 generate_voice.py "$tmp/voice.hex" "$tmp/voice.sfc"
python3 reference.py "$core" "$tmp/voice.sfc" "$tmp"
PCM_CAPTURE_FILE="$tmp/rtl-pcm.hex" bash test.sh
python3 verify_pcm.py "$tmp/voice.hex" "$tmp/rtl-pcm.hex" "$tmp/reference-pcm.hex"
