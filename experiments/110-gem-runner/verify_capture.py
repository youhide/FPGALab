#!/usr/bin/env python3
"""Independent arithmetic tilemap oracle and PNG encoder for actual RTL pixels."""
from pathlib import Path
import struct,zlib,sys
def expected_pixel(rom,x,y,player,gem,score):
    tx,ty=x//8,y//8
    if (tx,ty)==player:tile,group=2,1
    elif (tx,ty)==gem:tile,group=3,2
    elif ty==0 and 1<=tx<=score:tile,group=4,3
    elif tx in (0,15) or ty in (0,15):tile,group=1,0
    else:tile,group=0,0
    # Independently extract planar data from the original fixture ROM.
    plane=0x1000+tile*16+(y%8)*2
    bit=7-(x%8)
    color=((rom[plane]>>bit)&1)|(((rom[plane+1]>>bit)&1)<<1)
    index=0 if color==0 else 4*group+color
    off=0x1080+index*2
    return int.from_bytes(rom[off:off+2],'little')&0x7fff
def png(samples,path,scale=4):
    width=128*scale
    raw=bytearray()
    for y in range(width):
        raw.append(0)
        for x in range(width):
            v=samples[(y//scale)*128+x//scale]
            raw.extend(((v>>n)&31)*255//31 for n in (0,5,10))
    def chunk(kind,payload):
        return struct.pack(">I",len(payload))+kind+payload+struct.pack(">I",zlib.crc32(kind+payload)&0xffffffff)
    data=b"\x89PNG\r\n\x1a\n"+chunk(b'IHDR',struct.pack(">IIBBBBB",width,width,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(raw,9))+chunk(b'IEND',b'')
    Path(path).write_bytes(data)
def verify(rom,source,out,player,gem,score):
    samples=[int(v,16) for v in Path(source).read_text().split()]
    assert len(samples)==16384,len(samples)
    for y in range(128):
        for x in range(128):
            want=expected_pixel(rom,x,y,player,gem,score)
            assert samples[y*128+x]==want,(x,y,hex(samples[y*128+x]),hex(want))
    png(samples,out)
    print(f"{Path(source).name}: 16384 exact RGB555 pixels, player={player}, gem={gem}, score={score}")
if __name__=='__main__':
    rom=bytes(int(v,16) for v in Path(sys.argv[1]).read_text().split())
    source=Path(sys.argv[2]);out=Path(sys.argv[3]);out.mkdir(parents=True,exist_ok=True)
    for name,player,gem,score in [('initial',(2,2),(4,3),0),('collected',(4,3),(12,12),1),('moved',(3,3),(12,12),1)]:
        verify(rom,source/(name+'.hex'),out/(name+'.png'),player,gem,score)
