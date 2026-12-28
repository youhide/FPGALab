#!/usr/bin/env python3
"""Original headerless LoROM program, polling autojoy then reading both ports."""
from pathlib import Path
import sys
rom=bytearray([0xea]*32768)
rom[:12]=bytes.fromhex("a9008540a9818d0042cb80fd")
# PHA, clear RDNMI, poll busy set then busy clear, store complete controller words.
code=bytearray.fromhex("48ad1042ad12422901f0f9ad12422901d0f9")
for i in range(8):code.extend([0xad,0x18+i,0x42,0x85,0x50+i])
code.extend(bytes.fromhex("e6406840"))
rom[0x800:0x800+len(code)]=code
rom[0x7fc0:0x7fd5]=b'FPGALAB AUTOJOYPAD'.ljust(21,b' ')
rom[0x7fd5:0x7fdc]=bytes([0x20,0,5,0,1,0,0])
rom[0x7fdc:0x7fe0]=b'\xff\xff\x00\x00'
rom[0x7ffa:0x7ffe]=b'\x00\x88\x00\x80'
checksum=sum(rom)&0xffff
rom[0x7fdc:0x7fe0]=(checksum^0xffff).to_bytes(2,'little')+checksum.to_bytes(2,'little')
assert sum(rom)&0xffff==checksum
Path(sys.argv[1]).write_text(''.join(f'{v:02x}\n' for v in rom))
if len(sys.argv)>2:Path(sys.argv[2]).write_bytes(rom)
