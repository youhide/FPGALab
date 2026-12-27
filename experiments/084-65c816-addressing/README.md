# 084 · 65C816 register transfers and addressing

![Register widths and effective-address evidence](evidence.svg)

The instruction-stepped CPU now implements 100 distinct opcode paths
(previously 57), with direct-page, direct-page indexed, absolute indexed
and long indexed loads/stores, plus register transfers and accumulator
increment/decrement. The architecture checkpoint remains 128 bits.

The new data path distinguishes accumulator-width and index-width
memory operations. STZ uses accumulator width; LDX/LDY/STX/STY use index
width. Direct addressing uses bank zero, and aligned direct-page
indexing in emulation wraps within the selected page. Absolute and
long indexed addressing add the index to the full 24-bit base address.

This remains an instruction-boundary model. In particular, a two-byte
memory operation starting at a bank's final byte is still explicitly
rejected rather than silently assuming unverified high-byte addressing.
Conformance beyond the listed paths and pin-level timing is not claimed.

```sh
bash test.sh
# Optional Cyclone V structural mapping:
bash synth.sh
```

Architecture reference: [W65C816S datasheet](https://www.wdc65xx.com/wdc/documentation/w65c816s.pdf),
sections 2.6, 2.7, 7.2 and 7.3, and instruction/opcode tables.
All HDL, Rust reference and test program bytes are original.

[Study results](RESULTS.md)
