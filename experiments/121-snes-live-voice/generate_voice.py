#!/usr/bin/env python3
"""Original one-voice non-musical PCM diagnostic, no IPL bytes."""
from pathlib import Path
import sys
rom=bytearray([0xea]*32768);prog=[]
def emit(*v):prog.extend(v)
def put(a,v):emit(0xa9,v,0x8d,a&255,a>>8)
def read(a,d):emit(0xad,a&255,a>>8,0x85,d)
def wait(a,v):
    p=len(prog);emit(0xad,a&255,a>>8,0xc9,v,0xd0,(p-(len(prog)+7))&255)
def begin_block(dest,flag,marker):
    put(0x2142,dest&255);put(0x2143,dest>>8);put(0x2141,flag);put(0x2140,marker)
    if flag:wait(0x2140,marker)
def upload(source,length):
    emit(0xa2,0,0);loop=len(prog)
    emit(0xbd,source&255,source>>8,0x8d,0x41,0x21,0x8a,0x8d,0x40,0x21)
    pos=len(prog);emit(0xcd,0x40,0x21,0xd0,(pos-(len(prog)+5))&255)
    emit(0xe8,0xe0,length&255,length>>8,0xd0,(loop-(len(prog)+6))&255)
# Native mode, 8-bit A and 16-bit X, normal hardware port protocol.
emit(0x18,0xfb,0xe2,0x20,0xc2,0x10)
wait(0x2140,0xaa);wait(0x2141,0xbb)
begin_block(0x0200,1,0xcc);upload(0x9000,300)
begin_block(0x0600,1,0x2d);upload(0x9200,4)
begin_block(0x0700,1,5);upload(0x9400,319)
begin_block(0x0200,0,0x40)
wait(0x2140,0x5a);wait(0x2141,0xa5)
put(0x2142,0x33);put(0x2141,0x42)
wait(0x2143,0x99)
for i in range(4):read(0x217c+i,0x40+i)
put(0x2141,0x77);wait(0x2143,0x66);read(0x2142,0x44)
put(0x2141,0x55);wait(0x2143,0xd0)
for i in range(3):read(0x2140+i,0x45+i)
put(0x2141,0x66);wait(0x2143,0xd1)
for i in range(3):read(0x2140+i,0x48+i)
emit(0x38,0xfb,0xa9,0xa5,0x85,0x60)
put(0x4200,0x80);emit(0xcb,0x80,0xfd)
# Original emulation NMI: read B button; send one diagnostic trigger only
# when the button is set. Otherwise continue sleeping without sound.
handler=bytearray.fromhex("48ad1042a9018d1640a9008d1640ad16402901f005a9888d41216840")
rom[0xe00:0xe00+len(handler)]=handler
rom[:len(prog)]=prog
# Original SPC700 program. This is new user-program machine code, not the
# IPL ROM: establish ready bytes, poll a CPU command, perform arithmetic,
# store result in ARAM and return a second result from a separate block.
spc=bytearray.fromhex("e85ac4f4e8a5c4f5")
# wait: MOV A,$F5; CMP A,#$42; BNE wait
spc.extend(bytes.fromhex("e4f56842d0fa"))
# MOV A,$F6; CLRC; ADC #$17; EOR #$5A; MOV $0400,A; MOV $F6,A; ready.
spc.extend(bytes.fromhex("e4f6608817485ac50004c4f6e899c4f7"))
# Wait another command, read $0600 and transform, write memory/port, stop.
spc.extend(bytes.fromhex("e4f56877d0fae5000648ffc50104c4f6e866c4f7"))
def spc_put(addr,value):spc.extend([0x8f,value,addr])
def spc_wait(port,value):spc.extend([0xe4,port,0x68,value,0xd0,0xfa])
def spc_check(value):
    spc.extend([0x68,value,0xf0,4,0x8f,0xee,0xf7,0xff])
spc_wait(0xf5,0x55)
for i,target in enumerate((1,2,4)):
    spc_put(0xf1,0);spc_put(0xfa+i,target);spc_put(0xf1,1<<i)
    # Poll until nonzero, then confirm exact first count and read clear.
    spc.extend([0xe4,0xfd+i,0x68,0,0xf0,0xfa])
    spc_check(1);spc.extend([0xe4,0xfd+i]);spc_check(0)
    spc_put(0xf1,0);spc_put(0xf4+i,0x10+i)
spc_put(0xf7,0xd0);spc_wait(0xf5,0x66)
for addr,value in ((0,0x40),(1,0x30),(2,0),(3,0x10),(4,0),(5,0),(6,0),(7,0x60),
                    (0x0c,0x40),(0x1c,0x40),(0x5d,7),(0x6c,0x60)):
    spc_put(0xf2,addr);spc_put(0xf3,value)
for i,addr in enumerate((0x5d,3,7)):
    spc_put(0xf2,addr);spc.extend([0xe4,0xf3,0xc4,0xf4+i])
spc_put(0xf7,0xd1);spc_wait(0xf5,0x88);spc_put(0xf2,0x6c);spc_put(0xf3,0x20);spc_put(0xf2,0x4c);spc_put(0xf3,1);spc.append(0xff)
assert len(spc)<300,len(spc)
spc.extend(bytes([0])*(300-len(spc)));rom[0x1000:0x112c]=spc
rom[0x1200:0x1204]=bytes.fromhex("a1b2c3d4")
# Original non-musical diagnostic impulses, all four BRR filters.
sample=bytearray(319);sample[:4]=bytes.fromhex("00080008")
# One zero block leads and two zero blocks trail the four original impulse blocks, so
# nominal key-on/end phase differences do not obscure the sound itself.
for block in range(4):
    k=block+1;sample[256+9*k]=(4+block)<<4 | block<<2
    sample[257+9*k:265+9*k]=bytes((0x70,0x90,0x43,0xc1,0x0f,0x21,0xed,0x00))
sample[256+9*6]=1
rom[0x1400:0x153f]=sample
rom[0x7fc0:0x7fd5]=b'FPGALAB DSP VOICE'.ljust(21,b' ')
rom[0x7fd5:0x7fdc]=bytes([0x20,0,5,0,1,0,0])
rom[0x7fdc:0x7fe0]=b'\xff\xff\x00\x00';rom[0x7ffa:0x7ffe]=b'\x00\x8e\x00\x80'
checksum=sum(rom)&0xffff;rom[0x7fdc:0x7fe0]=(checksum^0xffff).to_bytes(2,'little')+checksum.to_bytes(2,'little')
assert sum(rom)&0xffff==checksum
Path(sys.argv[1]).write_text(''.join(f'{v:02x}\n' for v in rom))
if len(sys.argv)>2:Path(sys.argv[2]).write_bytes(rom)
print(f"Original uploader {len(prog)} bytes; three ARAM blocks 300 + 4 + 319 bytes")
