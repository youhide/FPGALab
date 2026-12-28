#!/usr/bin/env python3
"""Compare all five actual RGB555 crops from RTL and independent Snes9x."""
from pathlib import Path
import sys,hashlib
rtl,ref=map(Path,sys.argv[1:])
pairs=[('initial','initial'),('move-001','move-3'),('move-002','move-4'),('move-003','collected'),('move-004','moved')]
total=0
for a,b in pairs:
    x=[int(v,16) for v in (rtl/(a+'.hex')).read_text().split()]
    y=[int(v,16) for v in (ref/(b+'.hex')).read_text().split()]
    if len(x)!=16384 or x!=y:raise ValueError(f'reference mismatch {a}/{b}')
    if (rtl/(a+'.png')).read_bytes()!=(ref/(b+'.png')).read_bytes():raise ValueError('PNG mismatch')
    total+=len(x)
    print(f'{a} vs {b}: {len(x)} exact pixels, identical PNG {hashlib.sha256((rtl/(a+".png")).read_bytes()).hexdigest()}')
print(f'{total} actual RTL/Snes9x pixel comparisons passed')
