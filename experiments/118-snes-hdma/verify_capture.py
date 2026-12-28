#!/usr/bin/env python3
"""Independent original-ROM HDMA line schedule and full 256x224 pixel oracle."""
from pathlib import Path
import sys
from collections import Counter
from reference import full_png
rom=bytes(int(v,16) for v in Path(sys.argv[1]).read_text().splitlines())
samples=[int(v,16) for v in Path(sys.argv[2]).read_text().splitlines()]
priority3=1
def word(i):return int.from_bytes(rom[i:i+2],"little")
def planar(base,u,v,bpp):
    return sum(((rom[base+16*(p//2)+2*v+p%2]>>(7-u))&1)<<p for p in range(bpp))
counts=Counter()
def decode_table(table,indirect_mode):
    values=[]
    while True:
        ctrl=rom[table];table+=1
        if ctrl==0:break
        count=ctrl&127 or 128
        repeat=bool(ctrl&128)
        if indirect_mode:
            pointer=word(table)-0x8000;table+=2
        else:pointer=table
        for line in range(count):
            if line==0 or repeat:
                value=word(pointer)&1023;pointer+=2
            values.append(value)
        if not indirect_mode:table=pointer
    return values+[values[-1]]*(224-len(values))
direct=decode_table(0x4000,False)
indirect=decode_table(0x4020,True)
def expected(x,y):
    rank=0;value=word(0x1600);layer_used="backdrop"
    # Decode original direct and indirect table entries from ROM instead
    # of reading simulator line-state snapshots.
    hx=direct[y];vy=indirect[y]
    for layer,(base,sx,sy,size,bpp,scroll_x,scroll_y) in enumerate(((0x1800,2,1,16,4,hx,2),
             (0x2800,1,2,8,4,4,vy),(0x3800,1,1,8,2,7,5))):
        bx=(x+scroll_x)%(32*sx*size);by=(y+scroll_y+1)%(32*sy*size)
        tx=bx//size;ty=by//size
        screen=(ty//32)*sx+tx//32
        entry=word(base+2*(screen*1024+ty%32*32+tx%32))
        u=bx%size;v=by%size
        if entry&0x4000:u=size-1-u
        if entry&0x8000:v=size-1-v
        gfx=(0x1500+32*(2*(v//8)+u//8)) if layer==0 else 0x1580 if layer==1 else 0x15a0
        color=planar(gfx,u%8,v%8,bpp)
        low,high=[(6,9),(5,8),(1,11 if priority3 else 3)][layer]
        p=high if entry&0x2000 else low
        if color and p>rank:
            rank=p;value=word(0x1600+2*(((entry>>10)&7)*(1<<bpp)+color));layer_used=f"BG{layer+1}"
    for ox,oy,size,pal,hflip,vflip,priority in [(20,20,8,0,False,False,3),(24,24,8,1,False,False,2),
            (-4,60,8,1,False,False,1),(40,48,8,0,True,True,0),(70,70,16,1,False,True,3)]:
        if not(ox<=x<ox+size and oy<=y<oy+size):continue
        u=x-ox;v=y-oy
        if hflip:u=size-1-u
        if vflip:v=size-1-v
        tile=(v//8)*2+u//8
        color=planar(0x1000+32*tile,u%8,v%8,4)
        if color:
            if [2,4,7,10][priority]>rank:
                value=word(0x1100+pal*32+2*color);layer_used="OBJ"
            break
    counts[layer_used]+=1
    return value
wanted=[expected(x,y) for y in range(224) for x in range(256)]
assert len(samples)==len(wanted)
for i,(a,b) in enumerate(zip(samples,wanted)):
    if a!=b:raise RuntimeError(f"BG3 priority {priority3}, pixel {i%256},{i//256}: actual {a:04x} expected {b:04x}")
assert set(counts)=={"BG1","BG2","BG3","OBJ","backdrop"},counts
print(f"HDMA independent table schedule: 57,344 exact pixels; final layer contributions {sorted(counts.items())}")
if len(sys.argv)>3:
    full_png([samples[(y//2)*256+x//2] for y in range(448) for x in range(512)],512,448,Path(sys.argv[3]))
