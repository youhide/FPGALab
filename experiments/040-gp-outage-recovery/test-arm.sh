#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
bash ../039-armv7-linux/test-arm.sh outage
