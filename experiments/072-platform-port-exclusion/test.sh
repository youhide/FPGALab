#!/usr/bin/env bash
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
: "${MAIN_MISTER_DIR:?Set MAIN_MISTER_DIR to the pinned local source}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 "$here/prepare.py" "$MAIN_MISTER_DIR" "$tmp/overlay"
overlay="$tmp/overlay"
cxx="${CXX:-c++}"
"$cxx" -std=c++14 -Wall -Wextra -Werror -pthread -I"$overlay/fpgalab" \
    "$here/gate_test.cpp" "$overlay/fpgalab/bus_gate.cpp" -o "$tmp/gate-test"
timeout 10s "$tmp/gate-test"
"$cxx" -std=c++14 -Wall -Wextra -Werror -pthread -DFPGALAB_OWNER_ENABLED \
    -I"$overlay" -I"$overlay/fpgalab" \
    "$here/../071-quiescent-owner/runtime_test.cpp" "$overlay"/fpgalab/*.cpp -o "$tmp/runtime-test"
"$tmp/runtime-test"
"${CC:-cc}" -std=c99 -Wall -Wextra -Werror -pedantic -O2 \
    "$overlay/fpgalab/launcher.c" -o "$tmp/launcher"
"$cxx" -std=c++14 -Wall -Wextra -Werror -pthread -I"$overlay/fpgalab" \
    "$here/../071-quiescent-owner/supervisor_test.cpp" "$overlay/fpgalab/supervisor.cpp" \
    "$overlay/fpgalab/owner_v3.cpp" -o "$tmp/supervisor"
"$cxx" -std=c++14 -Wall -Wextra -Werror \
    "$here/../068-portable-guest-launcher/tests/stuck_guest.cpp" -o "$tmp/stuck"
timeout --kill-after=2s 10s "$tmp/supervisor" "$tmp/stuck" "$tmp/launcher"
