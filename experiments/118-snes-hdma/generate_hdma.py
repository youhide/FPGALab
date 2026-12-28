#!/usr/bin/env python3
"""Original two-channel HDMA Mode 1 LoROM, with no third-party game or artwork."""
from pathlib import Path
import sys
priority3=1
assert priority3 in (0,1)
rom=bytearray([0xea]*32768);prog=[]
def emit(*v):prog.extend(v)
def put(a,v):emit(0xa9,v,0x8d,a&255,a>>8)
def dma(mode,port,source,n):
    for i,v in enumerate((mode,port,source&255,source>>8,0,n,0)):put(0x4300+i,v)
    put(0x420b,1)
put(0x2100,0x80);put(0x2101,0);put(0x2105,0x11|(priority3<<3))
put(0x2115,0x80);put(0x2116,0);put(0x2117,0);dma(1,0x18,0x9000,32);dma(1,0x18,0x9020,32)
put(0x2116,0);put(0x2117,1);dma(1,0x18,0x9040,32);dma(1,0x18,0x9060,32)
put(0x2121,0);put(0x2122,0x41);put(0x2122,0x20)
put(0x2121,128);dma(0,0x22,0x9100,32);dma(0,0x22,0x9120,32)
def repeats(mode,port,source,count):
    for i,v in enumerate((mode,port,source&255,source>>8,0)):put(0x4300+i,v)
    emit(0xa2,0);loop=len(prog)
    put(0x4305,32);put(0x4306,0);put(0x420b,1)
    emit(0xe8,0xe0,count,0xd0,(loop-(len(prog)+5))&255)
# BG1 64x32 16x16, BG2 32x64 8x8, BG3 32x32 8x8.
put(0x2107,0x51);put(0x2108,0x5a);put(0x2109,0x60)
put(0x210b,0x32);put(0x210c,4)
put(0x2116,0);put(0x2117,0x20);dma(1,0x18,0x9500,32);dma(1,0x18,0x9520,32)
put(0x2116,0);put(0x2117,0x21);dma(1,0x18,0x9540,32);dma(1,0x18,0x9560,32)
put(0x2116,0);put(0x2117,0x30);dma(1,0x18,0x9580,32)
put(0x2116,0);put(0x2117,0x40);dma(1,0x18,0x95a0,16)
put(0x2121,0);repeats(0,0x22,0x9600,8)
for addr,high,source,count in ((0,0x50,0x9800,128),(0,0x58,0xa800,128),(0,0x60,0xb800,64)):
    put(0x2116,addr);put(0x2117,high);repeats(1,0x18,source,count)
for addr,value in ((0x210d,259),(0x210e,2),(0x210f,4),(0x2110,257),(0x2111,7),(0x2112,5)):
    put(addr,value&255);put(addr,value>>8)
put(0x2102,0);put(0x2103,0)
# Whole OAM initialized via bounded 32-byte native DMA chunks.
for j in range(17):dma(0,0x04,0x9200+32*j,32)
# Read known first entry, high table mirror & final address wrap into low.
for i,(a,b) in enumerate(((0,0),(0x10,1),(0xff,1))):
    put(0x2102,a);put(0x2103,b)
    for k in range(4 if i!=1 else 2):emit(0xad,0x38,0x21,0x85,0x40+sum((4,2,4)[:i])+k)
# Reset saved pointer, switch active display to objects only.
put(0x2102,0);put(0x2103,0);put(0x212c,0x17);put(0x2100,0x0f)
# Channel 0 direct mode 2 -> BG1 HOFS, channel 1 indirect mode 2 -> BG2 VOFS.
for base,mode,port,source in ((0x4300,2,0x0d,0xc000),(0x4310,0x42,0x10,0xc020)):
    for j,value in enumerate((mode,port,source&255,source>>8,0)):put(base+j,value)
put(0x4317,0);put(0x4200,0x80)
emit(0xa9,0,0x85,0x60,0xcb)
# Enable only after the first NMI wakes the CPU during VBlank.
put(0x420c,3);emit(0xcb,0x80,0xfd)
rom[:len(prog)]=prog
# NMI handler records each table pointer and line counter, increments field count, RTI.
handler=bytearray.fromhex("48ad1042")
for i,addr in enumerate((0x4308,0x4309,0x430a,0x4318,0x4319,0x431a)):
    handler.extend([0xad,addr&255,addr>>8,0x85,0x70+i])
handler.extend(bytes.fromhex("e6606840"))
assert len(prog)<0xe00
rom[0xe00:0xe00+len(handler)]=handler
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
for t in range(6):
    bpp=2 if t==5 else 4
    for y in range(8):
        for plane in range(bpp):
            row=[0 if ((x+y+t)%(3+(t%3)))==0 else (1+(x*2+y+t)%((1<<bpp)-1)) for x in range(8)]
            rom[0x1500+32*t+(plane//2)*16+y*2+plane%2]=sum(((c>>plane)&1)<<(7-x) for x,c in enumerate(row))
for i in range(128):
    if i==0:c=0x2041
    elif i<16:c=rgb(3+i,3+i%5,8+i%7)
    elif i<32:c=rgb(3+i%6,10+i%16,4+i%8)
    else:c=rgb(8+i%12,5+i%8,12+i%14)
    rom[0x1600+2*i:0x1602+2*i]=c.to_bytes(2,'little')
for layer,(base,screens_x,screens_y,pal) in enumerate(((0x1800,2,1,0),(0x2800,1,2,1),(0x3800,1,1,7))):
    for sy in range(screens_y):
        for sx in range(screens_x):
            for y in range(32):
                for x in range(32):
                    gx=x+sx*32;gy=y+sy*32
                    entry=(pal<<10)|(0x2000 if (gx+gy+layer)%2 else 0)|(0x4000 if gx%2 else 0)|(0x8000 if gy%2 else 0)
                    i=base+2*((sy*screens_x+sx)*1024+y*32+x)
                    rom[i:i+2]=entry.to_bytes(2,'little')
# Direct count 4 repeat, then 60 and 64 nonrepeat lines, terminate.
rom[0x4000:0x4000+16]=bytes([0x84,3,1,12,1,20,1,28,1,60,36,1,64,64,1,0])
# Indirect 2 repeat, then 64 and 32 nonrepeat lines, terminate.
rom[0x4020:0x402a]=bytes([0x82,0x00,0xc1,64,0x04,0xc1,32,0x06,0xc1,0])
rom[0x4100:0x4108]=bytes([1,1,9,1,17,1,40,1])
rom[0x7fc0:0x7fd5]=b'FPGALAB HDMA'.ljust(21,b' ')
rom[0x7fd5:0x7fdc]=bytes([0x20,0,5,0,1,0,0])
rom[0x7fdc:0x7fe0]=b'\xff\xff\x00\x00';rom[0x7ffa:0x7ffe]=b'\x00\x8e\x00\x80'
checksum=sum(rom)&0xffff;rom[0x7fdc:0x7fe0]=(checksum^0xffff).to_bytes(2,'little')+checksum.to_bytes(2,'little')
assert sum(rom)&0xffff==checksum
Path(sys.argv[1]).write_text(''.join(f'{v:02x}\n' for v in rom))
if len(sys.argv)>2:Path(sys.argv[2]).write_bytes(rom)
