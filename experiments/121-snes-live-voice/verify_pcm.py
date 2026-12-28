#!/usr/bin/env python3
"""Independent original BRR and fixed-phase Gaussian/direct-gain oracle."""
from pathlib import Path
import sys,struct,wave
sys.path.insert(0,str(Path(__file__).resolve().parent.parent/"120-snes-timers-brr"))
from brr_oracle import decode
def signed(n):return (n+32768)%65536-32768
def trim(samples):
    active=[i for i,s in enumerate(samples) if s!=(0,0)]
    if not active:raise RuntimeError("no audible diagnostic samples")
    return samples[active[0]:active[-1]+1],active[0],active[-1]
def load(path):return [tuple(signed(int(x,16)) for x in line.split()) for line in path.read_text().splitlines()]
def oracle(rom):
    base=0x1400+int.from_bytes(rom[0x1400:0x1402],"little")-0x700
    raw=decode(rom[base:base+63])
    history=[0,0,0];out=[]
    for n in raw:
        g=sum((p*k)//2048 for p,k in zip(history,(370,1305,374)))
        g=signed(g)&~1
        env=(g*(0x60<<4)//2048)&~1
        out.append(((env*0x40//128)*0x40//128,(env*0x30//128)*0x40//128))
        history=history[1:]+[n]
    return out
def main():
    rom=bytes(int(v,16) for v in Path(sys.argv[1]).read_text().splitlines())
    actual=load(Path(sys.argv[2]));a,start,end=trim(actual);want,_,_=trim(oracle(rom))
    if a!=want:raise RuntimeError(f"live PCM oracle mismatch: {len(a)} vs {len(want)}")
    assert len(a)==66
    print(f"66 exact aligned stereo samples vs independent integer Gaussian/direct-GAIN oracle (confirmed positions {start}–{end})")
    if len(sys.argv)>3 and sys.argv[3]!="-":
        b,ref_start,ref_end=trim(load(Path(sys.argv[3])))
        if a!=b:raise RuntimeError(f"Snes9x PCM pulse discrepancy {len(a)} vs {len(b)}")
        print(f"66 exact aligned stereo samples vs actual Snes9x output (reference positions {ref_start}–{ref_end})")
    if len(sys.argv)>4:
        scale=max(abs(v) for row in a for v in row)
        def points(channel):return " ".join(f"{35+i*14.4:.2f},{180-row[channel]*94/scale:.2f}" for i,row in enumerate(a))
        Path(sys.argv[4]).write_text(f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1020 355"><rect width="1020" height="355" rx="20" fill="#171b2a"/><g font-family="monospace" fill="#e8eaff"><text x="25" y="40" font-size="24">CONFIRMED LIVE DSP · ORIGINAL DIAGNOSTIC PULSE</text><text x="25" y="68" font-size="14" fill="#aab4cf">66 stereo samples · exact independent Gaussian and Snes9x · no speculative output</text><path d="M35 180H971" stroke="#52617e"/><polyline points="{points(0)}" fill="none" stroke="#86e0f2" stroke-width="3"/><polyline points="{points(1)}" fill="none" stroke="#c3a3f5" stroke-width="2"/><text x="35" y="310" font-size="15" fill="#86e0f2">Left</text><text x="135" y="310" font-size="15" fill="#c3a3f5">Right</text><text x="35" y="334" font-size="14">Nominal 32 kHz; pulse aligned for comparison, not absolute physical phase</text></g></svg>''')
    if len(sys.argv)>5:
        with wave.open(sys.argv[5],"wb") as f:
            f.setnchannels(2);f.setsampwidth(2);f.setframerate(32000);f.writeframes(b"".join(struct.pack("<hh",*row) for row in actual))
if __name__=="__main__":main()
