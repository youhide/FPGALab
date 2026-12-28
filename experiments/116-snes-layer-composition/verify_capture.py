#!/usr/bin/env python3
"""Compare captured layers against separately decoded original ROM geometry."""
from pathlib import Path
import sys
from collections import Counter
from reference import full_png
rom=bytes(int(v,16) for v in Path(sys.argv[1]).read_text().splitlines())
samples=[int(v,16) for v in Path(sys.argv[2]).read_text().splitlines()]
mode=int(sys.argv[3]);assert mode in (0,1)
counts=Counter()
def color_word(addr):return int.from_bytes(rom[addr:addr+2],"little")
def planar(base,u,v,bpp):
    return sum(((rom[base+16*(p//2)+2*v+p%2]>>(7-u))&1)<<p for p in range(bpp))
def expected(x,y):
    bx=x+3;by=y+3
    entry=color_word(0x1700+2*(32*(by//8)+bx//8))
    u=bx%8;v=by%8
    if entry&0x4000:u=7-u
    if entry&0x8000:v=7-v
    bg_color=planar(0x1500,u,v,4 if mode else 2)
    background=color_word(0x1600+2*bg_color)
    high=bool(entry&0x2000)
    for ox,oy,size,pal,hflip,vflip,priority in [(20,20,8,0,False,False,3),(24,24,8,1,False,False,2),
                                  (-4,60,8,1,False,False,1),(40,48,8,0,True,True,0),(70,70,16,1,False,True,3)]:
        if not(ox<=x<ox+size and oy<=y<oy+size):continue
        u=x-ox;v=y-oy
        if hflip:u=size-1-u
        if vflip:v=size-1-v
        tile=(v//8)*2+u//8
        obj_color=planar(0x1000+32*tile,u%8,v%8,4)
        if obj_color:
            obj_wins=not bg_color or priority==3 or (priority==2 and not high)
            counts[(priority,"transparent" if not bg_color else "high" if high else "low","OBJ" if obj_wins else "BG")]+=1
            return color_word(0x1100+pal*32+2*obj_color) if obj_wins else background
    return background
wanted=[expected(x,y) for y in range(128) for x in range(128)]
assert len(samples)==len(wanted)
for i,(a,b) in enumerate(zip(samples,wanted)):
    if a!=b:raise RuntimeError(f"mode {mode} pixel {i%128},{i//128}: RTL {a:04x} expected {b:04x}")
print(f"Mode {mode}: 16,384 exact RGB555 pixels; priority cases {sorted(counts.items())}")
assert len(counts)>=10
if len(sys.argv)>4:
    full_png([samples[(y//4)*128+x//4] for y in range(512) for x in range(512)],512,512,Path(sys.argv[4]))
