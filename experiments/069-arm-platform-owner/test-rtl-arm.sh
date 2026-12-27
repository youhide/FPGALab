#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")";src="$PWD"
[[ -n "${MISTER_TEMPLATE_DIR:-}" ]] || { echo 'set MISTER_TEMPLATE_DIR to the pinned template' >&2;exit 2; }
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="$tmp/target"
cc="${ARM_CC:-arm-none-linux-gnueabihf-gcc}"
cxx="${ARM_CXX:-arm-none-linux-gnueabihf-g++}"
qemu="$(realpath "$(command -v "${QEMU_ARM:-qemu-arm}")")"
target=armv7-unknown-linux-musleabihf
export CARGO_TARGET_ARMV7_UNKNOWN_LINUX_MUSLEABIHF_LINKER=rust-lld
export RUSTFLAGS="-C link-self-contained=yes -C target-feature=+crt-static"
cargo build --manifest-path ../066-v3-private-owner/Cargo.toml --locked --release --target "$target"
"$cc" -std=c99 -Wall -Wextra -Werror -pedantic -O2 -static -march=armv7-a -mfpu=vfpv3-d16 -mfloat-abi=hard ../068-portable-guest-launcher/c/launcher.c -o "$tmp/launcher-arm"
"$cxx" -std=c++14 -Wall -Wextra -Werror -pedantic -O2 -pthread -static -march=armv7-a -mfpu=vfpv3-d16 -mfloat-abi=hard ../068-portable-guest-launcher/cpp/supervisor.cpp ../066-v3-private-owner/cpp/owner_v3.cpp ../068-portable-guest-launcher/tests/v3_launcher.cpp -o "$tmp/owner-arm"
mkdir "$tmp/arm"
cp "$CARGO_TARGET_DIR/$target/release/v3-private-owner" "$tmp/arm/reset-guest"
cp "$CARGO_TARGET_DIR/$target/release/v3-private-owner" "$tmp/arm/normal-guest"
file "$tmp/owner-arm" "$tmp/launcher-arm" "$tmp/arm/normal-guest"
printf '#!/bin/sh\nexec "%s" -cpu cortex-a9 "%s" "$@"\n' "$qemu" "$tmp/launcher-arm" > "$tmp/launcher"
printf '#!/bin/sh\nexec "%s" -cpu cortex-a9 "%s" "$@"\n' "$qemu" "$tmp/arm/reset-guest" > "$tmp/reset-guest"
printf '#!/bin/sh\nexec "%s" -cpu cortex-a9 "%s" "$@"\n' "$qemu" "$tmp/arm/normal-guest" > "$tmp/normal-guest"
chmod 700 "$tmp/launcher" "$tmp/reset-guest" "$tmp/normal-guest"
python3 ../065-core-epoch/prepare.py "$MISTER_TEMPLATE_DIR" "$tmp/prepared"
cd ../045-mister-core-adapter
source sources.sh
for i in "${!sources[@]}";do
    case "${sources[i]}" in
        ../043-mister-extension/rtl/ext_gp_bridge.sv) sources[i]="$tmp/prepared/rtl/fpgalab_ext_gp_bridge.sv";;
        ../044-audio-pacer/rtl/pcm_pacer.sv) sources[i]="$tmp/prepared/rtl/fpgalab_pcm_pacer.sv";;
    esac
done
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -DACTUAL_HPS -I "$tmp/prepared" -s word_bridge -o "$tmp/bridge" "${sources[@]}" rtl/mister_emu.sv "$tmp/prepared/sys/hps_io.sv" ../058-owner-epoch/tests/reset_bridge.sv > "$tmp/compile.log" 2>&1 || { cat "$tmp/compile.log";exit 1; }
timeout --kill-after=2s 120s "$qemu" -cpu cortex-a9 "$tmp/owner-arm" "$tmp/reset-guest" "$tmp/normal-guest" "$tmp/bridge" "$tmp/launcher"
