#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
for experiment in experiments/[0-9][0-9][0-9]-*; do
    if [[ -f "$experiment/test.sh" ]]; then
        printf '\n=== %s ===\n' "$experiment"
        bash "$experiment/test.sh"
    fi
done
