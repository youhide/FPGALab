# 093 · 65C816 opcode decoder and scheduler boundaries

![Complete opcode decoder matrix and scheduler checkpoint evidence](evidence.svg)

The remaining five opcode values now have explicit instruction-level
paths: WDM's reserved signature slot, native 16-bit-index MVN/MVP
block transfers, WAI and STP. This completes the **256-value decoder
matrix**, not full 65C816 semantic/timing conformance.

Each block-move byte is an interruptible boundary. The byte read and
write retire before A/X/Y/DBR and the repeating PC advance; a later
checkpoint can resume the remaining bytes. WAI is represented as a
retained wait state; STP remains stopped until reset or an explicit
administrative checkpoint restore. Held instruction-boundary steps
have zero bus traffic rather than pretending an instruction retired.
Unmasked IRQ/NMI wake WAI through the existing interrupt entry,
while a masked IRQ clears the wait and resumes the next instruction.
The abstract interface does not model asynchronous pin timing.

Two formerly reserved high bits in the CPU checkpoint now carry
waiting/stopped. The revised composite frame checkpoint retains
these separately from the pending IRQ/NMI bits. This version does
not introduce real peripheral scheduling or claim a complete
console can execute a WAI inside the prior bounded frame program.

```sh
bash test.sh
# Optional structural mapping:
bash synth.sh
```

Architecture references: [W65C816S datasheet](https://www.wdc65xx.com/wdc/documentation/w65c816s.pdf)
and [WDC assembler addressing definitions](https://www.wdc65xx.com/wdc/documentation/Assembler_Linker.pdf#page=52).
Code and fixtures are original. Physical loading is not qualified.

[Study results and qualification boundary](RESULTS.md)
