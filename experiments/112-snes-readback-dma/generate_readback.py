#!/usr/bin/env python3
"""Original bounded PPU memory readback and reverse DMA LoROM fixture."""
from pathlib import Path
import sys
rom=bytearray([0xea]*32768);prog=[]
def emit(*v):prog.extend(v)
def put(addr,val):emit(0xa9,val,0x8d,addr&255,addr>>8)
def read(addr,dest):emit(0xad,addr&255,addr>>8,0x85,dest)
def vmaddr(a):put(0x2116,a&255);put(0x2117,a>>8)
def word(w):put(0x2118,w&255);put(0x2119,w>>8)
def reverse(mode,b,dest,n):
    for i,v in enumerate((0x80|mode,b,dest&255,dest>>8,0x7e,n,0)):put(0x4300+i,v)
    put(0x420b,1)
put(0x2100,0x80);put(0x4200,0);put(0x2115,0x80);vmaddr(0)
for w in (0x1234,0x5678,0x9abc,0xdef0):word(w)
vmaddr(0)
for i in range(8):read(0x2139+i%2,0x40+i)
put(0x2115,0);vmaddr(0)
for i in range(6):read(0x213a-i%2,0x48+i)
put(0x2115,0x80);vmaddr(0);emit(0xad,0x3a,0x21) # dummy high read
reverse(1,0x39,0x0200,8)
# Remap + increment 32 then verify through normal addressing.
put(0x2115,0x85);vmaddr(3);word(0x1357);word(0x2468)
put(0x2115,0x80);vmaddr(0x18);emit(0xad,0x3a,0x21)
for i in range(4):read(0x2139+i%2,0x54+i)
# Palette address and byte-selector wrap, high bit from PPU2 prior low read.
put(0x2121,0xff);put(0x2122,0xd5);put(0x2122,0xff)
put(0x2122,0x12);put(0x2122,0x34);put(0x2121,0xff)
for i in range(4):read(0x213b,0x50+i)
put(0x2121,0xff);reverse(0,0x3b,0x0210,4)
emit(0xa9,0xa5,0x85,0x60,0xcb,0x80,0xfd)
rom[:len(prog)]=prog
rom[0x7fc0:0x7fd5]=b'FPGALAB READBACK'.ljust(21,b' ')
rom[0x7fd5:0x7fdc]=bytes([0x20,0,5,0,1,0,0])
rom[0x7fdc:0x7fe0]=b'\xff\xff\x00\x00';rom[0x7ffc:0x7ffe]=b'\x00\x80'
checksum=sum(rom)&0xffff
rom[0x7fdc:0x7fe0]=(checksum^0xffff).to_bytes(2,'little')+checksum.to_bytes(2,'little')
assert sum(rom)&0xffff==checksum
Path(sys.argv[1]).write_text(''.join(f'{v:02x}\n' for v in rom))
if len(sys.argv)>2:Path(sys.argv[2]).write_bytes(rom)
print('Original readback fixture bytes',len(rom),'program bytes',len(prog))
