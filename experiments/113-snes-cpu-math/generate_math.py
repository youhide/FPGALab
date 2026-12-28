#!/usr/bin/env python3
"""Original 32 KiB LoROM arithmetic register fixture."""
from pathlib import Path
import sys
rom=bytearray([0xea]*32768);prog=[]
def emit(*v):prog.extend(v)
def put(a,v):emit(0xa9,v,0x8d,a&255,a>>8)
def read(a,d):emit(0xad,a&255,a>>8,0x85,d)
def wait(n):prog.extend([0xea]*n)
put(0x4200,0)
put(0x4202,255);put(0x4203,255);wait(8);read(0x4216,0x40);read(0x4217,0x41)
put(0x4203,1);wait(8);read(0x4216,0x42);read(0x4217,0x43)
for index,(dividend,divisor) in enumerate(((65535,255),(0x9234,0),(0x9234,7))):
    if index!=2:put(0x4204,dividend&255);put(0x4205,dividend>>8)
    put(0x4206,divisor);wait(16)
    for j in range(4):read(0x4214+j,0x44+index*4+j)
emit(0xa9,0xa5,0x85,0x60,0xcb,0x80,0xfd)
rom[:len(prog)]=prog
rom[0x7fc0:0x7fd5]=b'FPGALAB CPU MATH'.ljust(21,b' ')
rom[0x7fd5:0x7fdc]=bytes([0x20,0,5,0,1,0,0])
rom[0x7fdc:0x7fe0]=b'\xff\xff\x00\x00';rom[0x7ffc:0x7ffe]=b'\x00\x80'
checksum=sum(rom)&0xffff
rom[0x7fdc:0x7fe0]=(checksum^0xffff).to_bytes(2,'little')+checksum.to_bytes(2,'little')
assert sum(rom)&0xffff==checksum
Path(sys.argv[1]).write_text(''.join(f'{v:02x}\n' for v in rom))
if len(sys.argv)>2:Path(sys.argv[2]).write_bytes(rom)
print('Original arithmetic fixture bytes',len(rom),'program bytes',len(prog))
