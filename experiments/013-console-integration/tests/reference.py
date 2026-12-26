#!/usr/bin/env python3
"""Independent software oracle for the fixed diagnostic test session.
Inputs below are the corrected ones, not the speculative command sequence.
The memory and ISA contract is the one from experiment 010.
"""
ROM = [0x6800,0x1c00,0x3e00,0x3d00,0x2c00,0x4001,0x4403,0x9000,
       0x1c00,0x5d00,0x2c00,0x4001,0x4401,0x6800,0x7810,0x4407,0x9000,0x8000]
inputs = [(1,0),(0,2),(3,1),(0,0),(2,1),(1,0),(0,3),(2,2)]
ram = [(i*0x9e3779b9)&0xffffffff for i in range(4096)]
r = [0]*4
pc = timer = flags = frame = 0
barriers = []
for p1,p2 in inputs:
    buttons=p1|(p2<<2)
    for _ in range(31):
        ins=ROM[pc];op=ins>>12;d=(ins>>10)&3;s=(ins>>8)&3;imm=ins&255
        address=(r[s]+imm)&4095
        pc+=1;timer=(timer+1)&0xffffffff
        value=None
        if op==1:value=ram[address]
        elif op==2:ram[address]=r[d]
        elif op==3:value=r[d]+r[s]
        elif op==4:value=r[d]+imm
        elif op==5:value=r[d]^r[s]
        elif op==6:value=buttons
        elif op==7:
            if r[d]:pc=imm
        elif op==8:pc=imm
        elif op==9:
            frame+=1
            break
        else:raise ValueError("unknown instruction")
        if value is not None:
            r[d]=value&0xffffffff
            flags=int(r[d]==0)
    else:raise ValueError("no yield")
    state=[frame,pc,*r,timer,flags]
    mask=int(r[2]!=0)|((r[3]&1)<<1)
    print("".join(f"{v:08x}" for v in state[::-1]),mask)
    if frame%4==0:barriers.extend(ram)
for word in barriers:print(f"{word:08x}")
