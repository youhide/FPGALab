#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")";src="$PWD"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
cc="${ARM_CC:-arm-none-linux-gnueabihf-gcc}"
cxx="${ARM_CXX:-arm-none-linux-gnueabihf-g++}"
qemu="$(realpath "$(command -v "${QEMU_ARM:-qemu-arm}")")"
"$cc" --version | head -1
"$qemu" --version | head -1
# Ensure the rationale is reproducible on Main's GCC 10.2.1 baseline.
if "$cxx" -std=c++14 -fsyntax-only ../064-supervised-guest/cpp/supervisor.cpp > "$tmp/legacy.log" 2>&1;then
    echo "legacy GNU closefrom extension available on this toolchain"
else
    grep -F 'posix_spawn_file_actions_addclosefrom_np' "$tmp/legacy.log"
fi
"$cc" -std=c99 -Wall -Wextra -Werror -pedantic -O2 -static -march=armv7-a -mfpu=vfpv3-d16 -mfloat-abi=hard ../068-portable-guest-launcher/c/launcher.c -o "$tmp/launcher-arm"
"$cxx" -std=c++14 -Wall -Wextra -Werror -pedantic -O2 -pthread -static -march=armv7-a -mfpu=vfpv3-d16 -mfloat-abi=hard cpp/platform.cpp ../063-bounded-owner-word/cpp/bounded_word.cpp ../068-portable-guest-launcher/cpp/supervisor.cpp ../066-v3-private-owner/cpp/owner_v3.cpp tests/platform_tb.cpp -o "$tmp/platform-arm"
file "$tmp/launcher-arm" "$tmp/platform-arm"
# User-mode QEMU does not register an ARM binfmt handler here.
# Each child wrapper merely invokes the same QEMU on its ARM machine code.
printf '#!/bin/sh\nexec "%s" -cpu cortex-a9 "%s" "$@"\n' "$qemu" "$tmp/launcher-arm" > "$tmp/launcher"
printf '#!/bin/sh\nexec "%s" -cpu cortex-a9 "%s" "$@"\n' "$qemu" "$tmp/platform-arm" > "$tmp/guest"
chmod 700 "$tmp/launcher" "$tmp/guest"
timeout --kill-after=2s 25s "$qemu" -cpu cortex-a9 "$tmp/platform-arm" "$tmp/guest" "$tmp/launcher"
