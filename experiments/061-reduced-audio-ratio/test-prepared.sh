#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")";src="$PWD"
[[ -n "${MISTER_TEMPLATE_DIR:-}" ]] || { echo 'set MISTER_TEMPLATE_DIR to the exact pinned template' >&2;exit 2; }
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="$tmp/target"
python3 prepare.py "$MISTER_TEMPLATE_DIR" "$tmp/prepared"
python3 - "$tmp/prepared" <<'PY2'
import json,hashlib,sys
from pathlib import Path
p=Path(sys.argv[1]);m=json.loads((p/'FPGALAB_BUILD_MANIFEST.json').read_text())
assert m['extension_revision']=='057-transaction-trailer' and m['audio_revision']=='061-reduced-audio-ratio' and m['hardware_qualified'] is False
for n,d in m['local_sources'].items():assert hashlib.sha256((p/n).read_bytes()).hexdigest()==d
print("PASS: final candidate's 18 source hashes verified")
PY2
cd ../045-mister-core-adapter
source sources.sh
for i in "${!sources[@]}";do
    case "${sources[i]}" in
        ../043-mister-extension/rtl/ext_gp_bridge.sv) sources[i]="$tmp/prepared/rtl/fpgalab_ext_gp_bridge.sv";;
        ../044-audio-pacer/rtl/pcm_pacer.sv) sources[i]="$tmp/prepared/rtl/fpgalab_pcm_pacer.sv";;
    esac
done
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -DACTUAL_HPS -I "$tmp/prepared" -s word_bridge -o "$tmp/bridge" "${sources[@]}" rtl/mister_emu.sv "$tmp/prepared/sys/hps_io.sv" ../048-serialized-uio/tests/serialized_bridge.sv > "$tmp/compile.log" 2>&1 || { cat "$tmp/compile.log";exit 1; }
cd ../057-transaction-trailer
timeout --kill-after=2s 180s cargo run --locked --quiet -- "$tmp/bridge"
