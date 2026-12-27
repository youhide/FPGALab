# 082 · 65C816 interrupt rollback

![Pending interrupt state and replay evidence](evidence.svg)

The event-aware CPU from 081 is connected to the pooled-memory rollback
console. Its system checkpoint retains pending IRQ and NMI events
alongside the architectural CPU state and frame counter.

An original synthetic program enables IRQ, updates a memory counter,
and masks IRQ before returning to its frame entry. Original IRQ and NMI
handlers update the same counter, save and restore the accumulator, and
return through RTI. The next frame's events are derived from the previous
frame's input. Late corrections therefore change not only memory but
also events that have not yet been accepted.

The controller restores the pending event bits and CPU state together
with the journaled RAM. Events clear only when accepted by the CPU.
Reserved checkpoint bits are validated; invalid state and partial memory
operations fail closed.

```sh
bash test.sh
# Optional Cyclone V structural mapping:
bash synth.sh
```

No commercial ROM, physical board or external service is needed.
This is a deterministic instruction-boundary fixture, not a complete
SNES or a pin-level timing model.

[Study results](RESULTS.md)
