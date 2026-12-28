#!/usr/bin/env python3
"""Validate externally recorded substantive accesses and final state.

Null/dummy cycles are excluded; this is not cycle-accurate CPU testing.
Trace bytes are checked against a sparse RAM map modified by writes as
they occur, and the resulting map must exactly match the external final RAM.
"""
import collections
import hashlib
import json
from pathlib import Path
import sys

FILES={"ab.e.json":"445a40e68534f05cf091c417dc1dd4bf98e0291555e08333c5b84834f6c746f3"}
def pack(s):
    return sum(s[k]<<n for k,n in (
        ("a",0),("x",16),("y",32),("s",48),("d",64),("pc",80),
        ("dbr",96),("pbr",104),("p",112),("e",120)))

print(10000)
counts=collections.Counter()
for file,digest in FILES.items():
    raw=Path(sys.argv[1],file).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==digest,file
    rows=json.loads(raw)
    assert len(rows)==10000
    for row in rows:
        start=row["initial"].copy();end=row["final"]
        if start["e"]:
            if start["s"]>>8!=1:counts["canonicalized initial emulation S"]+=1
            start["s"]=0x100|(start["s"]&255)
        assert (not start["e"] or start["p"]&48==48)
        assert (not start["p"]&16 or (start["x"]<256 and start["y"]<256))
        ram=dict(start["ram"]);events=[]
        writes=set();aliases=0
        for addr,byte,signals in row["cycles"]:
            if byte is None:
                counts["dummy cycles excluded"]+=1
                continue
            write=signals[3]=="w"
            assert signals[3] in ("w","r")
            if write:
                ram[addr]=byte;writes.add(addr);counts["writes"]+=1
            else:
                assert ram[addr]==byte,(file,row["name"],addr)
                counts["reads"]+=1
                aliases+=addr in writes
            events.append((addr,write,byte))
        assert ram==dict(end["ram"]),(file,row["name"])
        assert events[0]==((start["pbr"]<<16)|start["pc"],False,int(file[:2],16))
        if any(a>>8!=1 for a,w,b in events[1:] if not w):counts["extended page-two PLB"]+=1
        print(f"{pack(start):032x} {pack(end):032x} 0 {len(events)} 0 0 0")
        for addr,write,byte in events:print(f"{addr:06x} {int(write)} {byte:02x}")
        counts["cases"]+=1
        counts["read after stack write aliases"]+=aliases
        if start["pbr"] and file[:2] in ("7c","fc"):counts["indexed nonzero PBR"]+=1
        if start["e"] and file[:2] in ("22","6b","fc") and any(a>>8!=1 for a,w,b in events if w or file[:2]=="6b" and a<65536 and a!=events[0][0]):
            counts["cross-page emulation stack transactions"]+=1
assert counts["cases"]==10000
print(dict(sorted(counts.items())),file=sys.stderr)
