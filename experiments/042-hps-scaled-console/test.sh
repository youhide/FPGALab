#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src="$PWD";cpu="$(realpath ../030-pipelined-cpu)";gp="$(realpath ../035-gp-mailbox)";scan="$(realpath ../041-shared-clock-scanout)";hps="$(realpath ../036-hps-console-probe)"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
python3 ../013-console-integration/tests/reference.py > "$tmp/reference.txt"
cd ../022-bounded-console-pool
source ./sources.sh
replaced=0
for i in "${!sources[@]}"; do
    case "${sources[i]}" in
        ../010-instruction-core/rtl/tiny_cpu.sv) sources[i]="$cpu/rtl/tiny_cpu.sv";replaced=$((replaced+1));;
        rtl/pooled_console_top.sv) sources[i]="$src/rtl/pooled_console_top.sv";replaced=$((replaced+1));;
        rtl/pooled_mailbox_console.sv) sources[i]="$src/rtl/pooled_mailbox_console.sv";replaced=$((replaced+1));;
        ../011-frame-presenter/rtl/frame_presenter.sv) sources[i]="$scan/rtl/scaled_presenter.sv";replaced=$((replaced+1));;
    esac
done
[[ "$replaced" == 4 ]] || { echo "unexpected source selection: $replaced" >&2;exit 2; }
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s hps_console_tb -o "$tmp/probe" "${sources[@]}" "$gp/rtl/gp_mailbox.sv" "$src/rtl/hps_console_probe.sv" "$hps/tests/hps_behavioral_stub.sv" "$src/tests/hps_console_tb.sv"
args=();if [[ -n "${CAPTURE_PATH:-}" ]]; then args+=("+capture=$CAPTURE_PATH");fi
timeout --kill-after=2s 120s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/probe" +reference="$tmp/reference.txt" "${args[@]}"
