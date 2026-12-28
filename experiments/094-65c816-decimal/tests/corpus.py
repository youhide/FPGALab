#!/usr/bin/env python3
"""Convert pinned SingleStepTests register/RAM fixtures to abstract bus vectors.

Only instruction bytes are read; no upstream cycle sequence is asserted.
The external corpus is not vendored.
"""
import collections
import hashlib
import json
from pathlib import Path
import sys

FILES={
    "69.e.json":"e5ce5587f641bb5d162ae5a009b494e51ed01f4cd8c85ef915e25def4e81065a",
    "69.n.json":"aeed02ea054a91e3a3668620943cabde6b4f99281c0a4d5e4f092d7d556a3990",
    "e9.e.json":"8acd107baf2acc923ecc26e934fe7871c717bd599c14c49051586889584c3b03",
    "e9.n.json":"55eb92acc42395d54c9e6ecefa1aa3d7b1e12994a85e6aace47eb4d41e13d62f",
}

def pack(s):
    return sum(s[k]<<n for k,n in (
        ("a",0),("x",16),("y",32),("s",48),("d",64),("pc",80),
        ("dbr",96),("pbr",104),("p",112),("e",120)))

cases=40000
print(cases)
counts=collections.Counter()
for file,digest in FILES.items():
    raw=Path(sys.argv[1],file).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==digest,file
    records=json.loads(raw)
    assert len(records)==10000
    for row in records:
        start=row["initial"].copy()
        end=row["final"]
        if start["e"]:
            # The corpus randomizes S high before imposing emulation
            # mode. Normalize the *initial* representation to page one;
            # the corpus final state is compared untouched.
            if start["s"]>>8!=1: counts["canonicalized initial emulation S"]+=1
            start["s"]=0x100|(start["s"]&255)
        assert (not start["e"] or start["p"]&48==48)
        assert (not start["p"]&16 or (start["x"]<256 and start["y"]<256))
        octets=2 if start["p"]&32 else 3
        ram=dict(start["ram"])
        assert ram==dict(end["ram"]),(file,row["name"])
        fetch=[(start["pbr"]<<16)|((start["pc"]+j)&65535) for j in range(octets)]
        assert all(addr in ram for addr in fetch)
        assert ram[fetch[0]]==int(file[:2],16)
        digits=2 if octets==2 else 4
        op=sum(ram[addr]<<(8*j) for j,addr in enumerate(fetch[1:]))
        if start["p"]&8:
            counts[f"{file[:2]} decimal {digits*4}-bit"]+=1
            if any((v>>(4*j))&15>9 for v in (start["a"],op) for j in range(digits)):
                counts["decimal invalid packed digit"]+=1
        else:counts["binary cases"]+=1
        print(f"{pack(start):032x} {pack(end):032x} 0 {octets} 0 0 0")
        for addr in fetch:print(f"{addr:06x} 0 {ram[addr]:02x}")
        counts["cases"]+=1
assert counts["cases"]==cases
print(dict(sorted(counts.items())),file=sys.stderr)
