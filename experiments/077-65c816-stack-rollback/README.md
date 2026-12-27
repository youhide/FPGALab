# 077 · 65C816 nested call stack rollback

The stack/call CPU from 076 now uses the existing bounded page-undo
engine for an input-dependent nested subroutine program. Both its return
addresses and stack data are ordinary acknowledged RAM writes, not
special state hidden from the rollback engine.

![Nested call and bounded stack/RAM rollback evidence](evidence.svg)

The original synthetic program runs a near call, saves registers,
calls a second bank, computes the current input sum and temporarily
pushes that sum on its stack before committing it to RAM. It returns
through both stack frames and advances its index register. This gives
the corrected input a measurable effect on stack memory as well as
on the regular data word.

```sh
bash test.sh
# Optional Cyclone V technology mapping:
bash synth.sh
```

Each frame executes sixteen instructions and thirteen byte stores.
The wrapper admits writes only to the single stack page and the
counter word's page; the eight-page pool covers four frames of this
immutable workload. Every byte store is acknowledged through the
ordinary word read/modify/write and before-image interface.
The registered admission stage holds the entire accepted command,
including the confirmation floor. No arbitrary game is allowed to
assume this bounded write budget.

[Study results](RESULTS.md)
