#!/usr/bin/env python3
"""Generate the original bounded diagnostic ROM and independent memory oracle."""
from pathlib import Path
import sys
rom={}
program=[]
def emit(*data):program.extend(data)
def put(addr,val):emit(0xa9,val,0x8d,addr&255,addr>>8)
def channel(ch,mode,b,a,count):
    vals=(mode,b,a&255,a>>8,0,count,0)
    for i,v in enumerate(vals):put(0x4300+16*ch+i,v)
for a,d in ((0x420d,1),(0x2100,0x80),(0x2115,0x80),(0x2116,0),(0x2117,0),(0x2121,0)):put(a,d)
channel(0,1,0x18,0x9000,16);channel(1,0,0x22,0x9020,8)
put(0x420b,3);put(0x2100,0x0f);put(0x4016,1);put(0x4016,0)
emit(0xad,0x16,0x40,0x29,1,0x8d,0x10,0,0xdb)
rom.update(enumerate(program));rom[0x7ffc]=0;rom[0x7ffd]=0x80
tiles=[0x935a^(0x0137*i) for i in range(8)]
colors=[0,0x1f,0x3e0,0x7c00]
expected={}
for i,w in enumerate(tiles):rom[0x1000+i*2]=w&255;rom[0x1001+i*2]=w>>8
for i,w in enumerate(colors):rom[0x1020+i*2]=w&255;rom[0x1021+i*2]=(w>>8)|128
for i in range(4):expected[0x8000+i]=tiles[2*i]|tiles[2*i+1]<<16
for i in range(2):expected[0xc000+i]=colors[2*i]|colors[2*i+1]<<16
out=Path(sys.argv[1])
with out.open("w") as f:
    f.write("// Generated from original generate_fixture.py; no game ROM.\n")
    f.write("module snes_diagnostic_rom(input logic [21:0] address,output logic [7:0] data);\n")
    f.write("always_comb begin case(address)\n")
    for a,v in sorted(rom.items()):f.write(f"22'h{a:06x}: data=8'h{v:02x};\n")
    f.write("default:data=8'hea;endcase end\nendmodule\n")
    f.write("module snes_diagnostic_oracle(input logic[15:0] address,input logic[31:0] baseline,input logic initialized,input logic pad,output logic[31:0] expected);\nalways_comb begin expected=baseline;if(initialized)case(address)\n")
    f.write("16'h0004:expected={baseline[31:8],7'b0,pad};\n")
    for a,v in sorted(expected.items()):f.write(f"16'h{a:04x}:expected=32'h{v:08x};\n")
    f.write("default:;endcase end\nendmodule\n")
