# 078 · 65C816 arithmetic and conditional control flow

![Exhaustive subtraction verification and mapping](evidence.svg)

Extend the original instruction-stepped CPU from 076 with binary
subtraction, comparisons, immediate BIT, flag control and the remaining
short conditional branches. The original byte request/accept bus and
128-bit instruction-boundary checkpoint do not change.

| New encoding | Operation |
|---|---|
| E9 | SBC immediate (binary only) |
| C9, E0, C0 | CMP, CPX, CPY immediate |
| 89 | BIT immediate (Z only) |
| 10, 30, 50, 70 | BPL, BMI, BVC, BVS |
| B8, 58, 78 | CLV, CLI, SEI |

Accumulator operations follow M width; index comparisons follow X
width. The binary subtractor preserves the high accumulator byte in
8-bit mode, implements the inverted-borrow carry convention, and
updates signed overflow independently of carry. Decimal SBC and ADC
remain explicit traps. Setting the interrupt-disable flag is supported;
interrupt delivery itself is not yet implemented.

Architecture reference:
[W65C816S datasheet](https://www.wdc65xx.com/wdc/documentation/w65c816s.pdf).
The Rust oracle computes subtraction as signed and unsigned differences,
rather than reproducing the complemented-operand RTL adder. No external
CPU implementation or game ROM is required.

```sh
bash test.sh
# Optional structural mapping:
bash synth.sh
```

[Study results](RESULTS.md)
