#!/usr/bin/env python3
"""Independent integer BRR specification oracle, original diagnostic data only."""
from pathlib import Path
import random,sys
def step(n,r,f,p,q):
    s=(n<<r)//2 if r<13 else (-2048 if n<0 else 0)
    value=s
    if f==1:value+=p+(-p)//16
    if f==2:value+=2*p+(-3*p)//32-q+q//16
    if f==3:value+=2*p+(-13*p)//64-q+(3*q)//16
    value=max(-32768,min(32767,value))%32768
    if value>=16384:value-=32768
    return value
def decode(blocks):
    p=q=0;result=[]
    for i in range(0,len(blocks),9):
        h=blocks[i]
        for b in blocks[i+1:i+9]:
            for n in (b>>4,b&15):
                if n>=8:n-=16
                v=step(n,h>>4,(h>>2)&3,p,q);result.append(v*2);q,p=p,v
        if h&1:break
    return result
def vectors(path):
    rng=random.Random(0x425252)
    edges=(-16384,-16383,-12345,-2048,-1,0,1,12345,16383)
    pairs=[(a,b) for a in edges for b in edges]+[(rng.randrange(-16384,16384),rng.randrange(-16384,16384)) for _ in range(47)]
    with path.open("w") as out:
        for p,q in pairs:
            for n in range(-8,8):
                for r in range(16):
                    for f in range(4):
                        v=step(n,r,f,p,q)
                        out.write(f"{n&15:x} {r:x} {f:x} {p&32767:04x} {q&32767:04x} {v&32767:04x}\n")
    print("131,072 original BRR arithmetic cases, including clipping and reserved ranges")
def verify(rom_path,pcm_path,svg=None):
    rom=bytes(int(v,16) for v in rom_path.read_text().splitlines())
    start=0x1400+int.from_bytes(rom[0x1400:0x1402],"little")-0x700
    actual=[int(v,16) for v in pcm_path.read_text().splitlines()]
    vals=decode(rom[start:start+36])
    assert actual==[v&65535 for v in vals],(actual,vals)
    print("64 actual raw PCM samples exact against independent integer BRR decoder")
    if svg:
        scale=max(1,max(abs(v) for v in vals))
        pts=" ".join(f"{36+i*15},{210-v*130/scale:.2f}" for i,v in enumerate(vals))
        svg.write_text(f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1020 390"><rect width="1020" height="390" rx="20" fill="#171b2a"/>
<g font-family="monospace" fill="#e8eaff"><text x="25" y="40" font-size="24">RAW BRR DECODER · ORIGINAL DIAGNOSTIC IMPULSES</text><text x="25" y="67" fill="#9bb5cf" font-size="15">Confirmed ARAM · 4×16 samples · exact integer oracle · NOT final DSP audio</text>
<path d="M36 210H981" stroke="#566480" stroke-width="1"/><polyline points="{pts}" fill="none" stroke="#8ee4f6" stroke-width="3"/>
<g fill="#bf9cf6" font-size="14">{''.join(f'<text x="{36+i*240}" y="92">FILTER {i}</text><path d="M{36+i*240} 110V345" stroke="#61708a" stroke-dasharray="3 5"/>' for i in range(4))}</g>
<text x="25" y="372" font-size="14" fill="#aab4cf">Actual sample extrema: {min(vals)} / {max(vals)} · 64 matched samples</text></g></svg>''')
if __name__=="__main__":
    if sys.argv[1]=="vectors":vectors(Path(sys.argv[2]))
    else:verify(Path(sys.argv[2]),Path(sys.argv[3]),Path(sys.argv[4]) if len(sys.argv)>4 else None)
