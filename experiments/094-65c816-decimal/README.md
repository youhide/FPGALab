# 094 · 65C816 packed-decimal arithmetic

![Packed-decimal pipeline and differential verification](evidence.svg)

The shared ADC/SBC execution path now supports the decimal flag in
8-bit and 16-bit accumulator modes. Each digit consumes the carry
from the previous corrected digit. Overflow is evaluated before
the final digit correction; negative and zero reflect the final
masked result. The 8-bit path preserves the hidden high accumulator
byte. The same logic executes immediate and all previously supported
memory addressing forms. Invalid packed-decimal digits have explicit
behavior, not a trap or undefined fixture.

The default Linux test expands the original independent Rust model.
An optional pinned [SingleStepTests/65816](https://github.com/SingleStepTests/65816/tree/307c63f5673c8c6b861c52f71ddb89212a227480)
corpus test also compares complete architectural states from four
external ADC/SBC immediate-mode data files, including binary cases.

```sh
bash test.sh
# Optional independent external corpus (four pinned data files):
bash test-corpus.sh
# Or point to a directory containing the same four verified files:
bash test-corpus.sh /path/to/corpus
# Optional structural mapping:
bash synth.sh
```

The external data are MIT-licensed under their upstream
[LICENCE](https://github.com/SingleStepTests/65816/blob/307c63f5673c8c6b861c52f71ddb89212a227480/LICENCE);
the files are downloaded into temporary storage, checked by SHA-256
and are not redistributed in this repository. The comparison uses
architectural state, immutable RAM bytes and abstract instruction
fetches; it does not compare physical bus-cycle timing.

Architecture reference: [W65C816S datasheet](https://www.wdc65xx.com/wdc/documentation/w65c816s.pdf).

[Read the measured results and remaining restrictions](RESULTS.md).
