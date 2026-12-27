# 085 · 65C816 indirect and stack-relative addressing

![Pointer fetching and rollback evidence](evidence.svg)

The instruction-stepped CPU adds both LDA and STA in seven addressing
forms: direct indirect, direct indexed indirect, direct indirect indexed,
direct long indirect, direct long indirect indexed, stack relative,
and stack relative indirect indexed.

A three-phase byte-pointer reader obtains the low/high/bank components
in bank zero. Short pointers use DBR for the target bank; long pointers
supply their own bank. Post-index addition operates on the full
24-bit target. Aligned emulation short direct pointers wrap within
the selected page, whereas long pointers can cross that page boundary.

The architectural checkpoint layout is unchanged. Pointer acquisition
is an in-flight operation: the CPU refuses a restore until the entire
instruction retires, including any writes. Explicit traps retain the
previous bank-end data-access restriction and conservatively fence
multi-byte pointers crossing the end of bank zero and an unaligned
emulation indexed-indirect pointer ending in FF.

```sh
bash test.sh
# Optional structural mapping:
bash synth.sh
```

References: [W65C816S datasheet](https://www.wdc65xx.com/wdc/documentation/w65c816s.pdf)
(sections 2.6 and 7.1–7.3), and [WDC assembler documentation](https://www.wdc65xx.com/wdc/documentation/Assembler_Linker.pdf#page=52)
(addressing mode definitions). Code and test programs are original.
This is not a complete console CPU or a pin-cycle-accurate bus model.

[Study results](RESULTS.md)
