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

FILES={
    "22.e.json":"0dded278502117ecf47f936fbdc1924cb109b72ef9f287a5a2279a82e440b1bd",
    "6b.e.json":"51fd1f03c2491b9e3896255d1eb7fb47091eb273759993161032e28d2d6185f8",
    "6c.e.json":"332962e716427e8055ac268199adb5b2487e8f173c488f28236707e7cb102cd6",
    "6c.n.json":"be7459ac0e5d5ef889ddaa69a9cd4a3686d9209d5d5ac6a4b15e47ccad0fa059",
    "7c.e.json":"ffd4d67fb5560ad5126c5e52661de528803862d90002095b5662a9af499975b0",
    "7c.n.json":"1be021d734c8f6b27376139d9ead3eda73b7d4f9da01a4677672e48664c29580",
    "dc.e.json":"828f70dd6eed5dfd39cb2a937689b060bc6eec6248983e8677edb1c36338eb2f",
    "dc.n.json":"739718ea6606ba314a422809d9855348a7e95e5282afe73916e2b65041f2b96e",
    "fc.e.json":"38266e983f7bf4500969ba4109ad30f649ba54712e587364b1b7aa4245d1b0bf",
    "fc.n.json":"5345997f0be4652df60cbf94de2ecb61ff26a6b9a7cae81ee55e5dec2232e789",
}
def pack(s):
    return sum(s[k]<<n for k,n in (
        ("a",0),("x",16),("y",32),("s",48),("d",64),("pc",80),
        ("dbr",96),("pbr",104),("p",112),("e",120)))

print(100000)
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
        print(f"{pack(start):032x} {pack(end):032x} 0 {len(events)} 0 0 0")
        for addr,write,byte in events:print(f"{addr:06x} {int(write)} {byte:02x}")
        counts["cases"]+=1
        counts["read after stack write aliases"]+=aliases
        if start["pbr"] and file[:2] in ("7c","fc"):counts["indexed nonzero PBR"]+=1
        if start["e"] and file[:2] in ("22","6b","fc") and any(a>>8!=1 for a,w,b in events if w or file[:2]=="6b" and a<65536 and a!=events[0][0]):
            counts["cross-page emulation stack transactions"]+=1
assert counts["cases"]==100000
print(dict(sorted(counts.items())),file=sys.stderr)
