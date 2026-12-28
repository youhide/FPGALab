#!/usr/bin/env python3
"""Classify every deliberate refusal in the retained complete corpus."""
import collections
import sys

hits=collections.Counter()
with open(sys.argv[1],encoding="ascii") as stream:
    cases=int(stream.readline())
    for _ in range(cases):
        initial,_,fault,count,*_=stream.readline().split()
        trace=[stream.readline().split() for _ in range(int(count))]
        if fault=="0":continue
        op=int(trace[0][2],16)
        state=int(initial,16)
        d=(state>>64)&65535;x=(state>>16)&65535
        assert (state>>120)&1 and d&255 and op&31==1
        assert int(count)==2 and (d+x+int(trace[1][2],16))&255==255
        hits[op]+=1
    assert not stream.readline()
assert sum(hits.values())==1026 and set(hits)=={1,0x21,0x41,0x61,0x81,0xa1,0xc1,0xe1}
print(f"PASS {sum(hits.values())} deliberate refusals are the one disputed address boundary, across {len(hits)} opcodes")
