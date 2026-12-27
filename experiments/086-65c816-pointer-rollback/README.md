# 086 · 65C816 mutable-pointer rollback

![Indirect address and rollback evidence](evidence.svg)

A deterministic ROM program uses the direct-page register, stores a
mutable pointer into RAM, fetches a target via LDA (dp), then updates it
through STA (dp). Remote input selects which of two target words is
written. The previously integrated native IRQ and NMI handlers still
use the real stack and update a separate event counter.

The rollback controller now rewinds the CPU, pending events, pointer
and both target words together. A late input can change the address of
a historical write, rather than just the value stored at a fixed address.
All four mutable application words fit in a single undo page; the
other admitted page contains the stack.

```sh
bash test.sh
# Optional Cyclone V structural mapping
bash synth.sh
```

No physical hardware or commercial ROM is needed. This is an original
synthetic instruction program and bounded rollback fixture, not a full
SNES CPU, timing model, or unrestricted general memory system.

[Study results](RESULTS.md)
