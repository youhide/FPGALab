#!/usr/bin/env python3
"""Pinned block-move programs, retaining complete instruction sequences."""
import hashlib, json, collections, sys
from pathlib import Path
FILES={
 "44.e.json":"58ed188b1a8c72b0bf55852a7b88b3ef108672be1f1bf8f168ca26a4c862e4f7",
 "44.n.json":"39a9b7e929d636e1553ed3163b8d2c6851e063915134685062856580b24824c6",
 "54.e.json":"7928b23fba517b8cb87df5fba08862843b87429abd0377c6cce808aef0d2d3b2",
 "54.n.json":"d6344e3a88a375cf932491656615855cb60ca806e3025d860cd1945871726ec2",
}
def pack(s):
    return sum(s[k]<<n for k,n in (("a",0),("x",16),("y",32),("s",48),("d",64),("pc",80),("dbr",96),("pbr",104),("p",112),("e",120)))
counts=collections.Counter()
print(400)
for file,digest in FILES.items():
    raw=Path(sys.argv[1],file).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==digest,file
    rows=json.loads(raw);assert len(rows)==100
    for row in rows:
        start=row["initial"].copy();end=row["final"]
        if start["e"]:
            if start["s"]>>8!=1:counts["canonicalized initial emulation S"]+=1
            start["s"]=0x100|(start["s"]&255)
        ram=dict(start["ram"]);events=[]
        for addr,byte,signals in row["cycles"]:
            if byte is None:
                counts["dummy cycles excluded"]+=1;continue
            write=signals[3]=="w";assert signals[3] in ("r","w")
            if write:ram[addr]=byte;counts["writes"]+=1
            else:assert ram[addr]==byte,(file,row["name"],addr);counts["reads"]+=1
            events.append((addr,write,byte))
        assert ram==dict(end["ram"]),(file,row["name"])
        moves=start["a"]+1;assert len(events)==moves*5 and moves<=1000
        for i in range(0,len(events),5):
            assert [e[1] for e in events[i:i+5]]==[False,False,False,False,True]
            assert events[i][2]==int(file[:2],16)
        assert end["a"]==65535
        counts["maximum transfer"]=max(counts["maximum transfer"],moves)
        counts["complete programs"]+=1;counts["moves"]+=moves
        if start["p"]&16:
            counts["X8 programs"]+=1
            sign=-1 if file[:2]=="44" else 1
            if not (0<=start["x"]+sign*moves<=255 and 0<=start["y"]+sign*moves<=255):
                counts["X8 wrap programs"]+=1
        print(f"{pack(start):032x} {pack(end):032x} {moves}")
        for addr,write,byte in events:print(f"{addr:06x} {int(write)} {byte:02x}")
assert counts["complete programs"]==400
print(dict(sorted(counts.items())),file=sys.stderr)
