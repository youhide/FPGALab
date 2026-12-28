#!/usr/bin/env python3
"""Check every actual captured RTL pixel against an independent original ROM oracle."""
from pathlib import Path
import sys
from reference import full_png
rom=bytes(int(v,16) for v in Path(sys.argv[1]).read_text().splitlines())
samples=[int(v,16) for v in Path(sys.argv[2]).read_text().splitlines()]
# Five original objects, fixed geometry, no background other than backdrop.
# Pixel oracle derives planar color directly from the ROM rather than RTL state.
def expected(x,y):
    for ox,oy,size,pal,hflip,vflip in [(20,20,8,0,False,False),(24,24,8,1,False,False),
                                   (-4,60,8,1,False,False),(40,48,8,0,True,True),(70,70,16,1,False,True)]:
        if not(ox<=x<ox+size and oy<=y<oy+size):continue
        u=x-ox;v=y-oy
        if hflip:u=size-1-u
        if vflip:v=size-1-v
        tile=(v//8)*2+u//8
        u%=8;v%=8
        color=sum(((rom[0x1000+tile*32+16*(p//2)+2*v+p%2]>>(7-u))&1)<<p for p in range(4))
        if color:return int.from_bytes(rom[0x1100+pal*32+2*color:0x1102+pal*32+2*color],"little")
    return 0x2041
wanted=[expected(x,y) for y in range(128) for x in range(128)]
assert len(samples)==len(wanted)
for i,(a,b) in enumerate(zip(samples,wanted)):
    if a!=b:raise RuntimeError(f"pixel {i%128},{i//128}: RTL {a:04x} expected {b:04x}")
print("Independent software pixel oracle: 16,384 exact RGB555 pixels")
if len(sys.argv)>3:
    # Nearest-neighbor expansion of the actual captured samples.
    full_png([samples[(y//4)*128+x//4] for y in range(512) for x in range(512)],512,512,Path(sys.argv[3]))
