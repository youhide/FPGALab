#!/usr/bin/env bash
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
: "${MAIN_MISTER_DIR:?Set MAIN_MISTER_DIR to the pinned local source}"
: "${1:?Provide a new output directory outside both source trees}"
test "$(arm-none-linux-gnueabihf-gcc -dumpfullversion)" = "10.2.1"
python3 "$here/prepare.py" "$MAIN_MISTER_DIR" "$1"
cd "$1"
make -j2 FPGALAB_OWNER=1
make FPGALAB_OWNER=1 fpgalab-launcher
make -j2
for artifact in bin-owner/MiSTer bin-owner/fpgalab-launcher bin/MiSTer; do
    arm-none-linux-gnueabihf-readelf -h "$artifact" | grep -E 'Machine:.*ARM'
done
arm-none-linux-gnueabihf-nm -C bin-owner/MiSTer.elf > bin-owner/symbols.txt
for symbol in fpgalab_owner_poll fpgalab_owner_invalidate fpgalab_owner_activate_explicit; do
    grep -F " T $symbol(" bin-owner/symbols.txt
done
arm-none-linux-gnueabihf-nm -C bin/MiSTer.elf > bin/symbols.txt
if grep -q ' T fpgalab_owner_' bin/symbols.txt; then
    echo 'Unexpected enabled owner in default build' >&2
    exit 1
fi
echo 'Cross-link validation passed; do not execute or install these artifacts.'
