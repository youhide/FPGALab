#!/usr/bin/env python3
"""Read-only evidence audit. Never builds or programs a device."""
import argparse
import hashlib
import json
import pathlib
import re

HERE=pathlib.Path(__file__).resolve().parent
LAB=HERE.parents[1]
TEMPLATE=json.loads((HERE.parent/'025-mister-adapter/template-manifest.json').read_text())
TOOL_HASH={
    'mistral/constids.inc':'7aa00c665cdad1ec2443555fbea8178d7c2dc8d64b851a7618fabff42deced57',
    'mistral/bitstream.cc':'c42868a5137fa6d494b133befb8cc0156c64b32548549712859655268869660d',
}
def require(condition,msg):
    if not condition:raise ValueError(msg)
def verify_files(root,hashes):
    root=root.resolve(strict=True)
    data={}
    for name,digest in hashes.items():
        p=root/name
        require(p.is_file() and p.resolve()==p,f'missing/non-regular pinned source {name}')
        b=p.read_bytes()
        require(hashlib.sha256(b).hexdigest()==digest,f'pinned source mismatch: {name}')
        data[name]=b
    return data
def hex_hash(value):
    return isinstance(value,str) and bool(re.fullmatch(r'[0-9a-f]{64}',value))
def check_route(row):
    require(isinstance(row.get('accepted'),bool),'missing route decision')
    require(isinstance(row.get('exit_code'),int),'missing route exit')
    samples=row.get('timing_samples')
    require(isinstance(samples,list),'missing timing samples')
    for s in samples:
        require(isinstance(s.get('met_target'),bool) and isinstance(s.get('mhz'),(int,float)),'invalid timing sample')
        require(s['mhz']>=0,'negative timing')
        if s['met_target']:require(s['mhz']>=50,'false timing pass')
    if row['accepted']:
        require(row['exit_code']==0 and samples and all(s['met_target'] for s in samples),'accepted route had failure')
        require(hex_hash(row.get('rbf_sha256')),'accepted route missing hash')
    else:
        require(row.get('rbf_sha256') is None,'rejected route retained hash')
def local_audit():
    directories=sorted((LAB/'experiments').glob('[0-9][0-9][0-9]-*'))
    require([int(p.name[:3]) for p in directories]==list(range(1,len(directories)+1)),'study index gap')
    index=(LAB/'README.md').read_text()
    docs=0;routes=0;accepted=0;rejected=0
    for p in directories:
        require(f'experiments/{p.name}' in index,f'missing README entry {p.name}')
        for name in ('README.md','RESULTS.md'):
            md=p/name;require(md.is_file(),f'missing {md.name} for {p.name}')
            content=md.read_text();docs+=1
            if name=='RESULTS.md':
                require(re.search(r'!?\[[^\]]*\]\([^)]*\.(?:svg|png|jpg|gif)(?:#[^)]*)?\)|<img\s',content,re.I),f'missing result visual: {p.name}')
            for dest in re.findall(r'\]\(([^)]+)\)|<img\s+[^>]*src="([^"]+)"',content):
                link=next(x for x in dest if x)
                local=link.split('#')[0].split(' ')[0]
                if local and not local.startswith(('https://','http://','mailto:','<','/')):
                    require((md.parent/local).exists(),f'missing local link {p.name}: {local}')
        result=p/'measurements.json'
        if result.is_file():
            model=json.loads(result.read_text())
            if p.name.startswith('027-'):
                for row in model.values():
                    require(row['fmax_mhz']>=row['constraint_mhz']==50 and hex_hash(row['rbf_sha256']),'invalid legacy model result')
                    routes+=1;accepted+=1
            else:
                for row in model if isinstance(model,list) else [model]:
                    check_route(row);routes+=1
                    if row['accepted']:accepted+=1
                    else:rejected+=1
    # Public source tree must not contain generated hardware images.
    for item in LAB.rglob('*'):
        require(not(item.is_file() and item.suffix.lower() in {'.rbf','.sof','.pof','.jic','.elf','.bit'}),f'hardware image in source tree: {item.name}')
    return {'studies':len(directories),'study_docs':docs,'route_records':routes,'accepted_offline_records':accepted,'rejected_records':rejected,'programming_allowed':False,'physical_qualified':False}
def framework_audit(template,nextpnr):
    data=verify_files(template,TEMPLATE['files'])
    toolbox=verify_files(nextpnr,TOOL_HASH)
    names=set()
    for name,contents in data.items():
        if name.startswith('sys/') and name.endswith(('.sv','.v')):
            names.update(re.findall(r'\b(cyclonev_hps_interface_[A-Za-z0-9_]+|altera_pll(?:_reconfig)?)\b',contents.decode(errors='strict')))
    backend=toolbox['mistral/constids.inc'].decode()
    exposed=sorted(x for x in names if re.search(r'\bX\('+re.escape(x)+r'\)',backend))
    missing=sorted(names-set(exposed))
    implementation=toolbox['mistral/bitstream.cc'].decode()
    require('TODO: configurable pull, IO standard' in implementation and 'V3P3_LVTTL_16MA_LVCMOS_2MA' in implementation,'I/O coverage assumption changed')
    return {'template_revision':TEMPLATE['revision'],'checked_template_files':len(data),'backend_revision':'62e659ed6748e9f60b2a4aa25dd4fe79a9605881','framework_vendor_identifiers':sorted(names),'identifiers_exposed_by_backend':exposed,'identifiers_not_exposed_by_backend':missing,'io_standard_configuration_incomplete':True,'full_framework_qualified':False,'programming_allowed':False}
if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--template',type=pathlib.Path)
    parser.add_argument('--nextpnr',type=pathlib.Path)
    a=parser.parse_args()
    require(bool(a.template)==bool(a.nextpnr),'provide both external source locations or neither')
    out={'local':local_audit()}
    if a.template:out['framework']=framework_audit(a.template,a.nextpnr)
    print(json.dumps(out,indent=2,sort_keys=True))
