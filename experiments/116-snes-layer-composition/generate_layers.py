#!/usr/bin/env python3
"""Original layered display LoROM, with no third-party game or artwork."""
from pathlib import Path
import sys
mode=int(sys.argv[3]) if len(sys.argv)>3 else 0
assert mode in (0,1)
rom=bytearray([0xea]*32768);prog=[]
def emit(*v):prog.extend(v)
def put(a,v):emit(0xa9,v,0x8d,a&255,a>>8)
def dma(mode,port,source,n):
    for i,v in enumerate((mode,port,source&255,source>>8,0,n,0)):put(0x4300+i,v)
    put(0x420b,1)
put(0x2100,0x80);put(0x2101,0);put(0x2105,mode)
put(0x2115,0x80);put(0x2116,0);put(0x2117,0);dma(1,0x18,0x9000,32);dma(1,0x18,0x9020,32)
put(0x2116,0);put(0x2117,1);dma(1,0x18,0x9040,32);dma(1,0x18,0x9060,32)
put(0x2121,0);put(0x2122,0x41);put(0x2122,0x20)
put(0x2121,128);dma(0,0x22,0x9100,32);dma(0,0x22,0x9120,32)
# Background tiles at word $2000, tile map at word $4000.
put(0x2107,0x40);put(0x210b,2)
put(0x2116,0);put(0x2117,0x20);dma(1,0x18,0x9500,32 if mode else 16)
put(0x2121,0);dma(0,0x22,0x9600,32)
# Map: 17 full 32-word rows for non-aligned x/y scroll.
for row in range(17):
    put(0x2116,(row*32)&255);put(0x2117,0x40+(row*32>>8))
    dma(1,0x18,0x9700+row*64,32);dma(1,0x18,0x9720+row*64,32)
put(0x210d,3);put(0x210d,0);put(0x210e,2);put(0x210e,0)
put(0x2102,0);put(0x2103,0)
# Whole OAM initialized via bounded 32-byte native DMA chunks.
for j in range(17):dma(0,0x04,0x9200+32*j,32)
# Read known first entry, high table mirror & final address wrap into low.
for i,(a,b) in enumerate(((0,0),(0x10,1),(0xff,1))):
    put(0x2102,a);put(0x2103,b)
    for k in range(4 if i!=1 else 2):emit(0xad,0x38,0x21,0x85,0x40+sum((4,2,4)[:i])+k)
# Reset saved pointer, switch active display to objects only.
put(0x2102,0);put(0x2103,0);put(0x212c,0x11);put(0x2100,0x0f)
emit(0xa9,0xa5,0x85,0x60,0xcb,0x80,0xfd)
rom[:len(prog)]=prog
rows=["00111100","01222210","12333321","12344321","12345321","12222221","01200210","01100110"]
for tile in range(4):
    for y,row in enumerate(rows):
        for plane in range(4):rom[0x1000+tile*32+(plane//2)*16+y*2+plane%2]=sum((((int(c)+tile-1)%5+1 if c!="0" else 0)>>plane&1)<<(7-x) for x,c in enumerate(row))
def rgb(r,g,b):return r|(g<<5)|(b<<10)
for i,p in enumerate(([0,rgb(28,5,2),rgb(31,14,2),rgb(31,21,6),rgb(31,31,22),rgb(13,28,31)],[0,rgb(2,10,28),rgb(5,18,31),rgb(8,24,31),rgb(16,31,31),rgb(31,31,31)])):
    for j in range(16):rom[0x1100+i*32+j*2:0x1102+i*32+j*2]=(p[j] if j<len(p) else 0).to_bytes(2,'little')
oam=bytearray(544)
for i in range(128):oam[4*i:4*i+4]=bytes([0,224,0,0])
for i,entry in enumerate(((20,20,0,0x30),(24,24,0,0x22),(252,60,0,0x12),(40,48,0,0xc0),(70,70,0,0xb2))):oam[4*i:4*i+4]=bytes(entry)
oam[512]=0x10 # Obj 2: signed 9-bit X=-4.
oam[513]=2 # Obj 4: large 16x16 size, vertically flipped.
rom[0x1200:0x1420]=oam
bgrows=["00111100","01223310","01223310","00111100","00111100","01223310","01223310","00111100"]
for y,row in enumerate(bgrows):
    for plane in range(4 if mode else 2):
        rom[0x1500+(plane//2)*16+y*2+plane%2]=sum((((int(c)*5 if mode else int(c))>>plane)&1)<<(7-x) for x,c in enumerate(row))
for i in range(16):
    color=0x2041 if i==0 else rgb(5+i%3,9+i%8,12+i%9)
    rom[0x1600+2*i:0x1602+2*i]=color.to_bytes(2,'little')
for y in range(17):
    for x in range(32):
        entry=(0x2000 if (x+y)%2 else 0) | (0x4000 if x%2 else 0) | (0x8000 if y%2 else 0)
        i=0x1700+2*(32*y+x);rom[i:i+2]=entry.to_bytes(2,'little')
rom[0x7fc0:0x7fd5]=b'FPGALAB LAYERS'.ljust(21,b' ')
rom[0x7fd5:0x7fdc]=bytes([0x20,0,5,0,1,0,0])
rom[0x7fdc:0x7fe0]=b'\xff\xff\x00\x00';rom[0x7ffc:0x7ffe]=b'\x00\x80'
checksum=sum(rom)&0xffff;rom[0x7fdc:0x7fe0]=(checksum^0xffff).to_bytes(2,'little')+checksum.to_bytes(2,'little')
assert sum(rom)&0xffff==checksum
Path(sys.argv[1]).write_text(''.join(f'{v:02x}\n' for v in rom))
if len(sys.argv)>2:Path(sys.argv[2]).write_bytes(rom)
