#!/usr/bin/env python3
"""Convert the measured 32x32 RGB555 image to a 384x384 nearest-neighbor PNG."""
from pathlib import Path
import struct,sys,zlib
samples=[int(x,16) for x in Path(sys.argv[1]).read_text().split()]
if len(samples)!=1024 or any(not 0<=x<32768 for x in samples):
    raise ValueError("expected 1024 RGB555 RTL samples")
scale=12
size=32*scale
raw=bytearray()
for y in range(size):
    raw.append(0)
    for x in range(size):
        v=samples[(y//scale)*32+x//scale]
        raw.extend(((v>>n)&31)*255//31 for n in (0,5,10))
def chunk(kind,payload):
    return struct.pack(">I",len(payload))+kind+payload+struct.pack(">I",zlib.crc32(kind+payload)&0xffffffff)
png=b"\x89PNG\r\n\x1a\n"+chunk(b'IHDR',struct.pack(">IIBBBBB",size,size,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(raw,9))+chunk(b'IEND',b'')
Path(sys.argv[2]).write_bytes(png)
