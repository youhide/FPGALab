#!/usr/bin/env bash
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
: "${MAIN_MISTER_DIR:?Set MAIN_MISTER_DIR to the pinned local source}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 "$here/prepare.py" "$MAIN_MISTER_DIR" "$tmp/overlay"
# Refuse an existing output instead of touching it.
if python3 "$here/prepare.py" "$MAIN_MISTER_DIR" "$tmp/overlay"; then exit 1; fi
# Refuse a source whose pinned anchor was modified.
cp -a "$MAIN_MISTER_DIR" "$tmp/mismatch"
printf '\n' >> "$tmp/mismatch/main.cpp"
if python3 "$here/prepare.py" "$tmp/mismatch" "$tmp/refused"; then exit 1; fi
test ! -e "$tmp/refused"
overlay="$tmp/overlay"
cxx="${CXX:-c++}"
"$cxx" -std=c++14 -Wall -Wextra -Werror -pthread -DFPGALAB_OWNER_ENABLED \
    -I"$overlay" -I"$overlay/fpgalab" \
    "$here/runtime_test.cpp" "$overlay"/fpgalab/*.cpp -o "$tmp/runtime-test"
"$tmp/runtime-test"
printf '#include "runtime.hpp"\nint main() { fpgalab_owner_poll(); fpgalab_owner_invalidate(); }\n' > "$tmp/disabled.cpp"
"$cxx" -std=c++14 -Wall -Wextra -Werror -I"$overlay/fpgalab" "$tmp/disabled.cpp" -o "$tmp/disabled"
"$tmp/disabled"
