# 095 · 65C816 control addresses and extended stack

![Program-bank pointers and emulation stack evidence](evidence.svg)

JSL and RTL now work with the full intermediate stack address in
emulation mode, canonicalizing S to page one at retirement. JMP
(abs,X) and JSR (abs,X) read their pointers from the program bank,
including wrap from FFFF to 0000. Unindexed JMP indirect and JML
indirect-long read pointer bytes in bank zero with 16-bit wrap.

JSR (abs,X) pushes the return address before fetching the upper
operand and reading the pointer. The sequence matters when
program bytes or the target pointer alias the stack. Directed mutable
RAM tests prove that the CPU observes the newly written bytes. The
execution remains instruction-stepped, with meaningful byte
transactions but no dummy bus cycles.

```sh
bash test.sh
# Optional broader retained local differential suite:
FULL_DIFFERENTIAL=1 bash test.sh
# Optional independent external corpus (10 pinned data files):
bash test-corpus.sh
bash test-corpus.sh /path/to/corpus
# Optional structural mapping:
bash synth.sh
```

The external [SingleStepTests/65816](https://github.com/SingleStepTests/65816/tree/307c63f5673c8c6b861c52f71ddb89212a227480)
data are MIT-licensed ([upstream LICENCE](https://github.com/SingleStepTests/65816/blob/307c63f5673c8c6b861c52f71ddb89212a227480/LICENCE)).
Files are verified by SHA-256 and are not redistributed.
Architecture reference: [W65C816S datasheet](https://www.wdc65xx.com/wdc/documentation/w65c816s.pdf).

[Measured results and qualification boundary](RESULTS.md).
