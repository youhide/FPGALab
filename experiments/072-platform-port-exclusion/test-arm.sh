#!/usr/bin/env bash
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cxx="${ARM_CXX:-arm-none-linux-gnueabihf-g++}"
qemu="${QEMU_ARM:-qemu-arm}"
test "$("$cxx" -dumpfullversion)" = 10.2.1
sysroot="$("$cxx" -print-sysroot)"
"$cxx" -std=c++14 -Wall -Wextra -Werror -O2 -pthread -I"$here" \
    "$here/gate_test.cpp" "$here/bus_gate.cpp" -o "$tmp/gate"
for i in 1 2 3; do
    timeout 15s "$qemu" -cpu cortex-a9 -L "$sysroot" "$tmp/gate"
done
