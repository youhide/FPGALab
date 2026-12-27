#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
if FPGALAB_NEGATIVE_REPLAY_TEST=1 bash test.sh abort > "$tmp/legacy.log" 2>&1; then
    cat "$tmp/legacy.log"; echo "unexpected success for legacy liveness policy" >&2; exit 1
fi
grep -F "authenticated replay prolonged idle session" "$tmp/legacy.log"
echo "PASS: legacy activity-based idle policy reproduced replay liveness failure"
