#!/usr/bin/env python3
"""Original Gem Runner LoROM-style fixture. No third-party source or assets."""
from pathlib import Path
import sys
RAM_X,RAM_Y,GEM_X,GEM_Y,SCORE=0x20,0x21,0x22,0x23,0x24
UP,DOWN,LEFT,RIGHT,OLDX,OLDY=0x25,0x26,0x27,0x28,0x29,0x2a
TILE,TX,TY,ATTR=0x2b,0x2c,0x2d,0x2e
class Asm:
    def __init__(self):self.data=bytearray();self.labels={};self.fix=[]
    @property
    def pc(self):return 0x8000+len(self.data)
    def at(self,addr):
        assert addr>=self.pc
        self.data.extend(b'\xea'*(addr-self.pc))
    def emit(self,*v):self.data.extend(v)
    def label(self,n):self.labels[n]=self.pc
    def imm(self,op,v):self.emit(op,v)
    def zp(self,op,v):self.emit(op,v)
    def abs(self,op,a):self.emit(op,a&255,a>>8)
    def branch(self,op,n):self.emit(op,0);self.fix.append((len(self.data)-1,n,'relative'))
    def jump(self,op,n):self.emit(op,0,0);self.fix.append((len(self.data)-2,n,'absolute'))
    def finish(self):
        for i,n,kind in self.fix:
            addr=self.labels[n]
            if kind=='relative':
                delta=addr-(0x8000+i+1)
                assert -128<=delta<=127,(n,delta)
                self.data[i]=delta&255
            else:self.data[i:i+2]=bytes([addr&255,addr>>8])
        return self.data
a=Asm()
def put(addr,val):a.imm(0xa9,val);a.abs(0x8d,addr)
def zput(addr,val):a.imm(0xa9,val);a.zp(0x85,addr)
def copy(src,dst):a.zp(0xa5,src);a.zp(0x85,dst)
def cfg(mode,b,source):
    for i,v in enumerate((mode,b,source&255,source>>8,0)):put(0x4300+i,v)
def dma(count):
    put(0x4305,count);put(0x4306,0);put(0x420b,1)
# Boot in forced blank, load five original 2bpp tiles and all used palettes.
for addr,val in ((0x2100,0x80),(0x4200,0),(0x2105,0),(0x2107,4),(0x210b,0),(0x212c,1),
                 (0x212d,0),(0x2130,0),(0x2131,0),(0x2133,0),(0x210d,0),(0x210d,0),
                 (0x210e,0xff),(0x210e,0xff),(0x2115,0x80),(0x2116,0),(0x2117,0)):put(addr,val)
cfg(1,0x18,0x9000)
for _ in range(5):dma(16)
put(0x2121,0);cfg(0,0x22,0x9080);dma(32)
# 16×16 crop of a 32-word map; each original row is transferred by DMA.
cfg(1,0x18,0x9100)
a.imm(0xa2,0);a.label('map_loop')
a.abs(0xbd,0x9400);a.abs(0x8d,0x2116);a.abs(0xbd,0x9410);a.abs(0x8d,0x2117);dma(32)
a.emit(0xe8);a.imm(0xe0,16);a.branch(0xd0,'map_loop')
for addr,val in ((RAM_X,2),(RAM_Y,2),(GEM_X,4),(GEM_Y,3),(SCORE,0)):zput(addr,val)
put(0x2100,15);put(0x4200,0x80)
a.label('main_wait');a.emit(0xcb);a.branch(0x80,'main_wait')
# NMI handler code uses only supported 8-bit emulation-mode instructions.
a.at(0x8800);a.label('nmi')
a.emit(0x48,0xda,0x5a);a.abs(0xad,0x4210) # clear RDNMI, save regs
put(0x4016,1);put(0x4016,0)
for _ in range(4):a.abs(0xad,0x4016)
for dest in (UP,DOWN,LEFT,RIGHT):
    a.abs(0xad,0x4016);a.imm(0x29,1);a.zp(0x85,dest)
copy(RAM_X,OLDX);copy(RAM_Y,OLDY)
# Single direction, borders stay solid.
for flag,coord,limit,op,name in ((UP,RAM_Y,1,0xc6,'up'),(DOWN,RAM_Y,14,0xe6,'down'),(LEFT,RAM_X,1,0xc6,'left'),(RIGHT,RAM_X,14,0xe6,'right')):
    a.zp(0xa5,flag);a.branch(0xf0,name+'_next')
    a.zp(0xa5,coord);a.imm(0xc9,limit);a.branch(0xf0,name+'_next')
    a.zp(op,coord);a.jump(0x4c,'moved')
    a.label(name+'_next')
a.jump(0x4c,'finish_nmi')
a.label('moved')
# Erase old player and select new.
copy(OLDX,TX);copy(OLDY,TY);zput(TILE,0);zput(ATTR,0);a.jump(0x20,'draw')
copy(RAM_X,TX);copy(RAM_Y,TY);zput(TILE,2);zput(ATTR,4);a.jump(0x20,'draw')
# Gem collected? update score and alternate its spawn.
a.zp(0xa5,RAM_X);a.zp(0xc5,GEM_X);a.branch(0xd0,'not_gem')
a.zp(0xa5,RAM_Y);a.zp(0xc5,GEM_Y);a.branch(0xd0,'not_gem')
a.zp(0xa5,SCORE);a.imm(0xc9,14);a.branch(0xf0,'score_draw')
a.zp(0xe6,SCORE)
a.label('score_draw');copy(SCORE,TX);zput(TY,0);zput(TILE,4);zput(ATTR,12);a.jump(0x20,'draw')
a.zp(0xa5,GEM_X);a.imm(0xc9,4);a.branch(0xd0,'gem_near')
zput(GEM_X,12);zput(GEM_Y,12);a.jump(0x4c,'gem_spawn')
a.label('gem_near');zput(GEM_X,4);zput(GEM_Y,3)
a.label('gem_spawn');copy(GEM_X,TX);copy(GEM_Y,TY);zput(TILE,3);zput(ATTR,8);a.jump(0x20,'draw')
a.label('not_gem');a.label('finish_nmi');a.emit(0x7a,0xfa,0x68,0x40)
a.label('draw')
a.zp(0xa6,TY);a.abs(0xbd,0x9400);a.emit(0x18);a.zp(0x65,TX);a.abs(0x8d,0x2116)
a.abs(0xbd,0x9410);a.imm(0x69,0);a.abs(0x8d,0x2117)
a.zp(0xa5,TILE);a.abs(0x8d,0x2118);a.zp(0xa5,ATTR);a.abs(0x8d,0x2119);a.emit(0x60)
assert a.pc<0x9000,hex(a.pc)
rom=bytearray([0xea]*32768);code=a.finish();rom[:len(code)]=code
tiles=[
["00000000","00000000","00100000","00000000","00000000","00000100","00000000","00000000"],
["33333333","32222223","32333323","32322323","32322323","32333323","32222223","33333333"],
["00111100","01222210","12333321","12322321","12222221","12111121","01200210","01100110"],
["00010000","00121000","01232100","12333210","01232100","00121000","00010000","00000000"],
["00000000","00111100","01233210","01233210","01233210","01233210","00111100","00000000"]]
def planar(rows):
    data=[]
    for row in rows:
        lo=sum((int(c)&1)<<(7-i) for i,c in enumerate(row))
        hi=sum(((int(c)>>1)&1)<<(7-i) for i,c in enumerate(row));data.extend((lo,hi))
    return bytes(data)
rom[0x1000:0x1050]=b''.join(planar(t) for t in tiles)
def rgb(r,g,b):return r|(g<<5)|(b<<10)
palette=[rgb(2,4,8),rgb(4,7,12),rgb(5,12,17),rgb(11,21,25),
    0,rgb(4,13,16),rgb(8,27,27),rgb(31,31,24),
    0,rgb(17,9,3),rgb(29,19,4),rgb(31,29,13),
    0,rgb(10,23,8),rgb(18,30,12),rgb(31,31,16)]
for i,w in enumerate(palette):rom[0x1080+i*2:0x1082+i*2]=w.to_bytes(2,'little')
def entry(x,y):
    if (x,y)==(2,2):return 2|0x0400
    if (x,y)==(4,3):return 3|0x0800
    if x in (0,15) or y in (0,15):return 1
    return 0
for y in range(16):
    for x in range(16):
        offset=0x1100+2*(y*16+x);rom[offset:offset+2]=entry(x,y).to_bytes(2,'little')
    address=0x0400+y*32;rom[0x1400+y]=address&255;rom[0x1410+y]=address>>8
# Original 32 KiB headerless LoROM image metadata (no external ROM).
rom[0x7fc0:0x7fd5]=b'GEM RUNNER LAB'.ljust(21,b' ')
rom[0x7fd5:0x7fdc]=bytes([0x20,0,5,0,1,0,0])
rom[0x7fdc:0x7fe0]=b'\xff\xff\x00\x00'
# Reset and emulation NMI vectors.
rom[0x7ffa:0x7ffc]=(0x8800).to_bytes(2,'little')
rom[0x7ffc:0x7ffe]=(0x8000).to_bytes(2,'little')
checksum=sum(rom)&0xffff
rom[0x7fdc:0x7fe0]=(checksum^0xffff).to_bytes(2,'little')+checksum.to_bytes(2,'little')
assert sum(rom)&0xffff==checksum
if len(sys.argv)>2:Path(sys.argv[2]).write_bytes(rom)
out=Path(sys.argv[1]);out.write_text(''.join(f'{v:02x}\n' for v in rom))
print(f'Original fixture: {len(rom)} bytes, program end {a.pc:04X}, NMI {a.labels["nmi"]:04X}')
