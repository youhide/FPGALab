#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")";src="$PWD"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="$tmp/target"
cargo fmt --check;cargo build --locked --quiet
"${CXX:-c++}" -std=c++17 -Wall -Wextra -Werror -pedantic -O2 -pthread ../064-supervised-guest/cpp/supervisor.cpp cpp/owner_v3.cpp tests/v3_supervisor.cpp -o "$tmp/owner"
ext="$(realpath ../065-core-epoch/rtl/ext_gp_bridge.sv)";pcm="$(realpath ../061-reduced-audio-ratio/rtl/pcm_pacer.sv)"
include="$(realpath ../025-mister-adapter/tests/fixture)";hps="tests/hps_stub.sv";flags=()
if [[ -n "${MISTER_TEMPLATE_DIR:-}" ]];then
    python3 ../065-core-epoch/prepare.py "$MISTER_TEMPLATE_DIR" "$tmp/prepared"
    include="$tmp/prepared";hps="$include/sys/hps_io.sv";flags=(-DACTUAL_HPS)
    ext="$tmp/prepared/rtl/fpgalab_ext_gp_bridge.sv";pcm="$tmp/prepared/rtl/fpgalab_pcm_pacer.sv"
fi
cd ../045-mister-core-adapter
source sources.sh
for i in "${!sources[@]}";do
    case "${sources[i]}" in
        ../043-mister-extension/rtl/ext_gp_bridge.sv) sources[i]="$ext";;
        ../044-audio-pacer/rtl/pcm_pacer.sv) sources[i]="$pcm";;
    esac
done
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -I "$include" "${flags[@]}" -s word_bridge -o "$tmp/bridge" "${sources[@]}" rtl/mister_emu.sv "$hps" ../058-owner-epoch/tests/reset_bridge.sv > "$tmp/compile.log" 2>&1 || { cat "$tmp/compile.log";exit 1; }
cp "$CARGO_TARGET_DIR/debug/v3-private-owner" "$tmp/reset-guest"
timeout --kill-after=2s 60s "$tmp/owner" "$tmp/reset-guest" "$CARGO_TARGET_DIR/debug/v3-private-owner" "$tmp/bridge"
