#!/usr/bin/env python3
"""Confirm the differential corpus actually reaches every opcode fetch."""
import sys

with open(sys.argv[1],encoding="ascii") as stream:
    cases=int(stream.readline())
    seen=set()
    nonfault=set()
    for _ in range(cases):
        initial,_,fault,count,_,_,accepted=stream.readline().split()
        state=int(initial,16)
        count=int(count)
        first=stream.readline().split() if count else None
        if first and not int(accepted):
            addr,write,value=first
            pc=(state>>80)&0xffff
            bank=(state>>104)&255
            assert int(addr,16)==(bank<<16)|pc and write=="0"
            opcode=int(value,16)
            seen.add(opcode)
            if fault=="0":nonfault.add(opcode)
        for _ in range(max(0,count-1)):stream.readline()
    assert not stream.readline()
missing=set(range(256))-seen
no_success=set(range(256))-nonfault
assert not missing and not no_success,(sorted(missing),sorted(no_success))
print(f"PASS {len(seen)} opcode fetch values and {len(nonfault)} nonfault decoder paths in the differential corpus")
