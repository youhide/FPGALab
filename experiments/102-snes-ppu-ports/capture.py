#!/usr/bin/env python3
"""Convert verified RTL RGB555 samples into a nearest-neighbor diagnostic PNG."""
from pathlib import Path
import struct,sys,zlib
samples=[int(x,16) for x in Path(sys.argv[1]).read_text().split()]
if len(samples)!=256 or any(not 0<=x<32768 for x in samples):
    raise ValueError("expected four 8x8 RTL RGB555 tiles")
scale=24
size=16*scale
def rgb(v):
    return bytes(((v>>n)&31)*255//31 for n in (0,5,10))
raw=bytearray()
for y in range(size):
    raw.append(0)
    for x in range(size):
        tx,ty=x//scale,y//scale
        tile=(ty//8)*2+tx//8
        raw.extend(rgb(samples[tile*64+(ty%8)*8+tx%8]))
def chunk(kind,payload):
    return struct.pack(">I",len(payload))+kind+payload+struct.pack(">I",zlib.crc32(kind+payload)&0xffffffff)
png=b"\x89PNG\r\n\x1a\n"+chunk(b'IHDR',struct.pack(">IIBBBBB",size,size,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(raw,9))+chunk(b'IEND',b'')
Path(sys.argv[2]).write_bytes(png)
