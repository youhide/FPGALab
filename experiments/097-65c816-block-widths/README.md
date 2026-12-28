# 097 · 65C816 block moves in every index width

![Block-move width and whole-transfer verification](evidence.svg)

MVN and MVP now support all native M/X combinations and emulation.
The accumulator count is always 16 bits, each byte transfers between
the source and destination banks, and indices advance/decrement
at their selected width. An 8-bit index wraps independently from
the full accumulator count. Each completed byte is an interruptible
checkpoint boundary; the PC returns to the opcode until count
underflow, when the instruction finishes.

A directed RAM test also runs the full 65,536-byte transfer count in native and emulation.

PLB also now uses the full intermediate stack address in emulation,
canonicalizing S only on retirement, as documented for this
extended stack pull. A page-two read at S=01FF is verified.

```sh
bash test.sh
FULL_DIFFERENTIAL=1 bash test.sh # optional broader local suite
bash test-corpus.sh              # optional pinned external complete moves
bash test-corpus.sh /path/to/corpus
bash synth.sh                    # optional structural mapping
```

The independent [SingleStepTests/65816](https://github.com/SingleStepTests/65816/tree/307c63f5673c8c6b861c52f71ddb89212a227480)
files contain full block-transfer programs, not just one byte.
The converter validates complete RAM maps and meaningful bus
operations; the RTL runs every byte in sequence without restoration
between bytes. Corpus files are SHA-256 verified, MIT-licensed
([upstream LICENCE](https://github.com/SingleStepTests/65816/blob/307c63f5673c8c6b861c52f71ddb89212a227480/LICENCE)),
and not redistributed.

Architecture reference: [W65C816S datasheet, section 3.5.9](https://www.wdc65xx.com/wdc/documentation/w65c816s.pdf)
and [Altirra Hardware Reference Manual, extended stack addressing](https://www.cpcwiki.eu/imgs/0/04/Altirra_Hardware_Reference_Manual_-_20240921.pdf#page=56).

[Measured results and qualification boundary](RESULTS.md).
