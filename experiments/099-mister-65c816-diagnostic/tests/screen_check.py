#!/usr/bin/env python3
"""Independent tile renderer for the complete captured PASS frame."""
import re,sys
from pathlib import Path
BG=bytes.fromhex("0b1423");CARD=bytes.fromhex("17293b")
ACCENT=bytes.fromhex("75e4ed");TEXT=bytes.fromhex("e7f2f8")
MUTED=bytes.fromhex("91a6b9");GREEN=bytes.fromhex("39d98a");GOOD=bytes.fromhex("123e30")
FONT={}
original=Path("../024-board-status-video/rtl/status_video.sv").read_text()
for char,bits in re.findall(r"8'h([0-9a-f]+):glyph=35'b([01]+)",original,re.I):
    FONT[chr(int(char,16))]=bits
state="400400008000200001FFAF06002235BF"
labels={
    2:(3,"FPGALAB 65C816",TEXT),3:(3,"AUTONOMOUS ROLLBACK",MUTED),4:(3,"PASS",GREEN),
    6:(3,"COUNTERS / HEX",MUTED),8:(3,"COMMANDS",TEXT),
    10:(3,"CORRECTIONS",TEXT),12:(3,"REFUSALS",TEXT),14:(3,"PUBLICATIONS",TEXT),
    17:(3,"EXPECTED CPU / HEX",MUTED),18:(3,state,ACCENT),19:(3,"EXPECTED FRAME",TEXT),
    20:(3,"OBSERVED CPU / HEX",MUTED),21:(3,state,ACCENT),22:(3,"OBSERVED FRAME",TEXT),
    26:(3,"MENU RESET TO REPEAT",MUTED),27:(3,"DIAGNOSTIC / NOT A GAME CORE",MUTED),
}
values={8:"004A",10:"0020",12:"0008",14:"0042",19:"00000022",22:"00000022"}
header=b"P6\n640 480\n255\n";data=Path(sys.argv[1]).read_bytes()
assert data.startswith(header)
actual=data[len(header):];assert len(actual)==640*480*3
for y in range(480):
    for x in range(640):
        row,col=y//16,x//16
        bg=CARD if 1<=col<=38 and (1<=row<=5 or 7<=row<=15 or 17<=row<=23) else BG
        if col==1 and 1<=row<=5:bg=ACCENT
        if row==4 and 3<=col<=38:bg=GOOD
        char=" ";foreground=TEXT
        if row in labels:
            pos,label,ink=labels[row]
            if pos<=col<pos+len(label):char=label[col-pos];foreground=ink
        if row in values and 20<=col<20+len(values[row]):
            char=values[row][col-20];foreground=TEXT
        gx=(x//2)%8;gy=(y//2)%8
        glyph=FONT.get(char,"0"*35)
        expected=foreground if gx<5 and gy<7 and glyph[gy*5+gx]=="1" else bg
        offset=(y*640+x)*3
        assert actual[offset:offset+3]==expected,(x,y,actual[offset:offset+3].hex(),expected.hex(),char)
print("PASS 307200 exact RGB pixels against independent Python tile/glyph renderer, complete PASS telemetry frame")
