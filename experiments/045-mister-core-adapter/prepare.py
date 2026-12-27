#!/usr/bin/env python3
"""Prepare a separate external MiSTer evaluation checkout. Never program hardware."""
import argparse,hashlib,json,re,shlex
from pathlib import Path

HERE=Path(__file__).resolve().parent
LAB=HERE.parents[1]
MANIFEST=json.loads((HERE.parent/'025-mister-adapter/template-manifest.json').read_text())

def prepare(source,output):
    source=source.resolve(strict=True)
    if output.exists() or output.is_symlink():
        raise ValueError('output already exists')
    output=output.resolve()
    if output==source or source in output.parents or output==LAB or LAB in output.parents:
        raise ValueError('output must be outside the lab and upstream checkout')
    verified={}
    for name,expected in MANIFEST['files'].items():
        file=source/name
        if not file.is_file() or file.resolve()!=file:
            raise ValueError(f'missing or non-regular pinned source: {name}')
        data=file.read_bytes()
        if hashlib.sha256(data).hexdigest()!=expected:
            raise ValueError(f'upstream source changed: {name}')
        verified[name]=data
    # The same explicit source list is used by the behavioral wrapper simulation.
    listing=(HERE/'sources.sh').read_text()
    match=re.search(r'^sources=\((.*?)\)\s*$',listing,re.M|re.S)
    if not match:
        raise ValueError('missing source list')
    originals={'Template.sv':(HERE/'rtl/mister_emu.sv').read_bytes()}
    for name in shlex.split(match.group(1)):
        src=(HERE/name).resolve(strict=True)
        if LAB not in src.parents or src.suffix!='.sv':raise ValueError('bad lab source')
        dest='rtl/fpgalab_'+src.name
        if dest in originals:raise ValueError(f'duplicate source basename {dest}')
        originals[dest]=src.read_bytes()
    output.mkdir()
    for name,data in {**verified,**originals}.items():
        dest=output/name;dest.parent.mkdir(parents=True,exist_ok=True);dest.write_bytes(data)
    assignments=['set_global_assignment -name SDC_FILE Template.sdc']
    assignments += [f'set_global_assignment -name SYSTEMVERILOG_FILE {name}' for name in originals]
    (output/'files.qip').write_text('\n'.join(assignments)+'\n')
    (output/'FPGALAB_BUILD_MANIFEST.json').write_text(json.dumps({
        'template_revision':MANIFEST['revision'],
        'local_sources':{name:hashlib.sha256(data).hexdigest() for name,data in originals.items()},
        'quartus_project':'Template.qpf',
        'status':'prepared only; not compiled with Quartus or programmed',
        'hardware_qualified':False
    },indent=2)+'\n')
    print(f'Prepared {len(verified)} verified external files and {len(originals)} original lab sources. No board programming.')

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('template',type=Path);parser.add_argument('output',type=Path)
    a=parser.parse_args();prepare(a.template,a.output)
