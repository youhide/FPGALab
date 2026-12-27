# 088 · 65C816 memory ALU matrix

![Shared addressing and memory arithmetic verification](evidence.svg)

Six accumulator ALU families (ORA, AND, EOR, ADC, CMP and SBC) now
reuse the 14 non-immediate operand acquisition modes already developed
for LDA and STA. The decoder separates the operation from address
formation, instead of instantiating independent arithmetic/data paths
for each encoding. This adds 84 opcode paths and brings the implemented
subset to 198 of 256 distinct encodings.

The shared instruction boundary, byte bus handshake, register widths
and 128-bit architectural checkpoint remain intact. All previous
conservative address-boundary restrictions still apply. Decimal
addition/subtraction remains an explicit unsupported-operation trap,
including memory operands.

```sh
bash test.sh
# Optional Cyclone V structural mapping:
bash synth.sh
```

Architecture reference: [W65C816S datasheet](https://www.wdc65xx.com/wdc/documentation/w65c816s.pdf),
instruction and opcode tables. HDL, Rust reference and memory programs
are original.

[Study results](RESULTS.md)
