#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")";src="$PWD"
[[ -n "${MISTER_TEMPLATE_DIR:-}" ]] || { echo "set MISTER_TEMPLATE_DIR to the pinned template" >&2;exit 2; }
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="$tmp/target"
cargo build --locked --quiet
"${CXX:-c++}" -std=c++17 -Wall -Wextra -Werror -pedantic -O2 -pthread cpp/supervisor.cpp ../062-owner-ipc/cpp/owner.cpp tests/rtl_supervisor.cpp -o "$tmp/owner"
python3 ../061-reduced-audio-ratio/prepare.py "$MISTER_TEMPLATE_DIR" "$tmp/prepared"
cd ../045-mister-core-adapter
source sources.sh
for i in "${!sources[@]}";do
    case "${sources[i]}" in
        ../043-mister-extension/rtl/ext_gp_bridge.sv) sources[i]="$tmp/prepared/rtl/fpgalab_ext_gp_bridge.sv";;
        ../044-audio-pacer/rtl/pcm_pacer.sv) sources[i]="$tmp/prepared/rtl/fpgalab_pcm_pacer.sv";;
    esac
done
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -DACTUAL_HPS -I "$tmp/prepared" -s word_bridge -o "$tmp/bridge" "${sources[@]}" rtl/mister_emu.sv "$tmp/prepared/sys/hps_io.sv" ../048-serialized-uio/tests/serialized_bridge.sv > "$tmp/compile.log" 2>&1 || { cat "$tmp/compile.log";exit 1; }
timeout --kill-after=2s 60s "$tmp/owner" "$CARGO_TARGET_DIR/debug/supervised-guest" "$tmp/bridge"
