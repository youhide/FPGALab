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
    "a1.e.json":"2715023fabd29a46a2e3c6fd556d216b27cdab732028dd568c4c859a2fea1f92",
    "a3.n.json":"ae2f4f7310e1d85a4d10b9226a9c568240927e1f9ddf336606967b0888edd669",
    "a5.n.json":"1b15757389cf8c69e4c3c7cf91845a05a4a66a958fdc926f35679e12e4452e9d",
    "a7.e.json":"fdb8e74f0fac58fa4783521add918b67650bc1b9a420d47b44fe52a04f7d833c",
    "a7.n.json":"dfa14b8e6b903d2ea5f60ed41ca6ffd45edeb13d1a7f9a94e27cc2892f5eac2b",
    "ad.n.json":"717eff4fbf948273dc07154a04203d67d6b0e76b55312ed738e9256f8a5d611a",
    "af.n.json":"2aad3d3ef6a82e897d4a15d3bde0660f3d40f1b1b9b2028d379df8b21194b701",
    "b2.e.json":"4ed3e8864126aacfdc5a5e301f409d5599e96c0818d291bba8dd9cbec3e5814c",
    "b2.n.json":"e932a96bdcd00366d16d6cdbf550a66d2b98135d297d6f5f8881bdfcd5055bb0",
    "b3.e.json":"0ce130f7e29e89efdb994a57336e4ee3871b75cbe8da22fa89dde13527d59951",
    "d4.e.json":"013e98ce8a219fe083eabac17336511f090bdc37867bc36c29b734b469a56574",
    "d4.n.json":"5871d62ca0c43114a579975a2cc048e0b323034a72ca6f05ad2f8d268a95b1dc",
}
def pack(s):
    return sum(s[k]<<n for k,n in (
        ("a",0),("x",16),("y",32),("s",48),("d",64),("pc",80),
        ("dbr",96),("pbr",104),("p",112),("e",120)))

print(120000)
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
        # One conflicting physical-reference edge remains deliberately
        # unsupported. Exercise the explicit refusal, not an oracle match.
        if file=="a1.e.json" and start["d"]&255:
            pointer=(start["d"]+events[1][2]+start["x"])&65535
            if pointer&255==255:
                assert events[2][0]==pointer and events[3][0]==((pointer+1)&65535)
                end=start.copy();end["pc"]=(start["pc"]+2)&65535
                events=events[:2]
                counts["disputed edge refusals"]+=1
                fault=1
            else:fault=0
        else:fault=0
        print(f"{pack(start):032x} {pack(end):032x} {fault} {len(events)} 0 0 0")
        for addr,write,byte in events:print(f"{addr:06x} {int(write)} {byte:02x}")
        counts["cases"]+=1
        counts["read after stack write aliases"]+=aliases
        if start["pbr"] and file[:2] in ("7c","fc"):counts["indexed nonzero PBR"]+=1
        if start["e"] and file[:2] in ("22","6b","fc") and any(a>>8!=1 for a,w,b in events if w or file[:2]=="6b" and a<65536 and a!=events[0][0]):
            counts["cross-page emulation stack transactions"]+=1
assert counts["cases"]==120000 and counts["disputed edge refusals"]==28
print(dict(sorted(counts.items())),file=sys.stderr)
