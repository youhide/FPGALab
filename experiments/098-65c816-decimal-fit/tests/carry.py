#!/usr/bin/env python3
"""Exhaustive local truth-table checks for decimal digit propagation."""
from itertools import product

digits=0
for subtract,left,right,carry in product((0,1),range(16),range(16),(0,1)):
    complement=15-right if subtract else right
    raw=left+complement
    full=raw+carry
    serial=full-6 if subtract and full<16 else full+6 if not subtract and full>9 else full
    g=raw>=(16 if subtract else 10)
    p=raw==(15 if subtract else 9)
    out=g or p and carry
    adjusted=full-6 if subtract and not out else full+6 if not subtract and out else full
    assert out==(serial>15)
    assert adjusted%16==serial%16
    digits+=1
groups=0
for states in product((0,1,2),repeat=4):
    # Kill/pass/generate are mutually exclusive for each digit.
    g=[s==2 for s in states];p=[s==1 for s in states]
    for carry in (0,1):
        serial=[bool(carry)]
        for i in range(4): serial.append(g[i] or p[i] and serial[-1])
        prefix=[bool(carry),
            g[0] or p[0] and carry,
            g[1] or p[1] and g[0] or all(p[:2]) and carry,
            g[2] or p[2] and g[1] or all(p[1:3]) and g[0] or all(p[:3]) and carry,
            g[3] or p[3] and g[2] or all(p[2:4]) and g[1] or all(p[1:4]) and g[0] or all(p[:4]) and carry]
        assert [bool(x) for x in prefix]==serial
        groups+=1
print(f"PASS {digits} decimal digit truth-table rows and {groups} four-digit carry-state combinations")
