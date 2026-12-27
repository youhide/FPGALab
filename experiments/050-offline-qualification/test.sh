#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
python3 tests.py
python3 audit.py
