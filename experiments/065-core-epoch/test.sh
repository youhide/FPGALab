#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")";tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="$tmp/target"
cargo fmt --check; cargo test --locked --quiet
for variant in regular exhausted;do
    flags=();[[ "$variant" != exhausted ]] || flags=(-DNEAR_EXHAUSTION)
    "${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 "${flags[@]}" -s core_epoch_tb -o "$tmp/probe" rtl/ext_gp_bridge.sv ../032-hps-gp-probe/rtl/gp_echo.sv tests/core_epoch_tb.sv
    "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/probe"
done

if [[ -n "${MISTER_TEMPLATE_DIR:-}" ]];then
    src="$PWD";python3 prepare.py "$MISTER_TEMPLATE_DIR" "$tmp/prepared"
    python3 - "$tmp/prepared" <<'PY2'
import json,hashlib,re,sys
from pathlib import Path
p=Path(sys.argv[1]);m=json.loads((p/'FPGALAB_BUILD_MANIFEST.json').read_text())
assert m['extension_revision']=='065-core-epoch' and m['audio_revision']=='061-reduced-audio-ratio' and m['hardware_qualified'] is False
for n,d in m['local_sources'].items():assert hashlib.sha256((p/n).read_bytes()).hexdigest()==d
text=(p/'sys/hps_io.sv').read_text()
for constant in re.findall(r"'h([0-9a-fx?]+)",text,re.I):
 if len(constant)>4:continue
 pattern=constant.lower().rjust(4,'0')
 for command in (0xf6a0,0xf6a1,0xf6a2,0xf6a3,0xf6a4):
  assert not all(a in ('x','?') or a==b for a,b in zip(pattern,f'{command:04x}')),(constant,command)
print("PASS: v3 candidate source hashes and five pinned extension prefix collision checks")
PY2
    cd ../045-mister-core-adapter
    source sources.sh
    for i in "${!sources[@]}";do
        case "${sources[i]}" in
            ../043-mister-extension/rtl/ext_gp_bridge.sv) sources[i]="$tmp/prepared/rtl/fpgalab_ext_gp_bridge.sv";;
            ../044-audio-pacer/rtl/pcm_pacer.sv) sources[i]="$tmp/prepared/rtl/fpgalab_pcm_pacer.sv";;
        esac
    done
    "${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -DACTUAL_HPS -I "$tmp/prepared" -s word_bridge -o "$tmp/bridge" "${sources[@]}" rtl/mister_emu.sv "$tmp/prepared/sys/hps_io.sv" ../058-owner-epoch/tests/reset_bridge.sv > "$tmp/compile.log" 2>&1 || { cat "$tmp/compile.log";exit 1; }
    cd "$src";timeout --kill-after=2s 60s cargo run --locked --quiet -- "$tmp/bridge"
fi
