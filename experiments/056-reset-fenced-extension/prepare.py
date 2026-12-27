#!/usr/bin/env python3
"""Prepare the reset-fenced evaluation candidate; never compile/program."""
import argparse
import hashlib
import json
import runpy
from pathlib import Path

HERE = Path(__file__).resolve().parent
BASE = HERE.parent / '045-mister-core-adapter'
ENTRY = 'rtl/fpgalab_ext_gp_bridge.sv'

def prepare(template, output):
    base = runpy.run_path(str(BASE / 'prepare.py'))
    base['prepare'](template, output)
    manifest_path = output / 'FPGALAB_BUILD_MANIFEST.json'
    manifest = json.loads(manifest_path.read_text())
    old = output / ENTRY
    if hashlib.sha256(old.read_bytes()).hexdigest() != manifest['local_sources'][ENTRY]:
        raise ValueError('prepared extension hash mismatch')
    updated = (HERE / 'rtl/ext_gp_bridge.sv').read_bytes()
    old.write_bytes(updated)
    manifest['local_sources'][ENTRY] = hashlib.sha256(updated).hexdigest()
    manifest['extension_revision'] = '056-reset-fenced-extension'
    manifest['status'] = 'reset-fenced candidate; not compiled with Quartus or programmed'
    manifest_path.write_text(json.dumps(manifest, indent=2) + '\n')
    print('Replaced only the prepared extension; hardware_qualified remains false.')

if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('template', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    prepare(args.template, args.output)
