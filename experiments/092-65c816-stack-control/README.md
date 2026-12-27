# 092 · 65C816 stack and control transfers

![Extended stack and pointer control evidence](evidence.svg)

The CPU adds stack transfers for the direct register and data/program
banks, three word-push forms, long relative branch, and four indirect
control encodings. The previously retained stack/page invariant is
extended for the special multi-byte emulation pushes and pulls:
individual byte addresses may cross the stack page, then the
architectural stack pointer returns to page one at retirement.

Indexed-indirect JMP/JSR are deliberately restricted to program bank
zero until nonzero-bank pointer placement and physical bus ordering
are qualified. Indirect control and PEI pointer reads crossing the
bank-zero boundary remain conservative traps.

```sh
bash test.sh
# Optional structural mapping:
bash synth.sh
```

This adds 13 encoding paths (251 of 256), not complete ISA conformance.
The remaining block move, wait/stop and reserved opcode and the prior
binary-only/word-boundary limitations are explicitly outside the
verified subset. References: [W65C816S datasheet](https://www.wdc65xx.com/wdc/documentation/w65c816s.pdf),
section 7.1/7.2 and opcode tables,
and [WDC assembler addressing documentation](https://www.wdc65xx.com/wdc/documentation/Assembler_Linker.pdf#page=52).
Original implementation and test programs only.

[Study results](RESULTS.md)
