# 096 · 65C816 data-address boundaries

![Bank-zero wrapping, 24-bit progression and measured boundary verification](evidence.svg)

Native word access now distinguishes address provenance from
numerical address. A direct or stack-relative access increments
within bank zero; absolute, long and indirect data accesses
increment the linear 24-bit address. Multi-byte pointer reads remain
in bank zero (with existing page-aligned emulation rules).

This removes the broad bank-end refusal without turning address zero
into a special case based on the numerical bank alone. Stores and
read-modify-write result bytes follow the same address policy.

One narrow emulation (dp,X) edge remains deliberately refused:
unaligned D with a computed pointer at xxFF. The external emulator
corpus and an independently documented hardware behavior disagree
on the second byte. This is an explicit qualification boundary.

```sh
bash test.sh
FULL_DIFFERENTIAL=1 bash test.sh # optional broader local suite
bash test-corpus.sh             # optional pinned external fixtures
bash test-corpus.sh /path/to/corpus
bash synth.sh                   # optional structural mapping
```

Architecture reference: [March 2024 W65C816S datasheet, sections 3.2–3.5](https://www.wdc65xx.com/wdc/documentation/w65c816s.pdf).
For the disputed behavior, see the [Altirra Hardware Reference Manual,
Extended direct page addressing, page 55](https://www.cpcwiki.eu/imgs/0/04/Altirra_Hardware_Reference_Manual_-_20240921.pdf#page=55).

External [SingleStepTests/65816](https://github.com/SingleStepTests/65816/tree/307c63f5673c8c6b861c52f71ddb89212a227480)
data remain in temporary storage and are SHA-256 verified;
[upstream MIT LICENCE](https://github.com/SingleStepTests/65816/blob/307c63f5673c8c6b861c52f71ddb89212a227480/LICENCE).
No corpus is redistributed.

[Measured results and qualification boundary](RESULTS.md).
