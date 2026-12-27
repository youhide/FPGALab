# 081 · 65C816 interrupt boundaries

![Interrupt priority, stack and replay evidence](evidence.svg)

The original instruction-stepped CPU now implements BRK, COP and RTI,
widening its implemented instruction encodings from 54 to 57. It also
accepts IRQ and pending NMI events at an explicit instruction boundary.

The new `cpu816_interrupt` interface accepts a maskable IRQ level and
an **already retained** NMI event. NMI takes priority. The
`interrupt_accepted` pulse identifies which event was accepted, not
whether its stack writes and vector reads have retired yet. Restore
takes precedence over both events and a step; activity during busy
cycles cannot inject a new event.

An upstream deterministic scheduler must retain NMI events until
accepted and include that pending state in its own checkpoint. This
interface intentionally does not claim pin-level edge detection,
synchronizer timing, ABORT, WAI, STP or cycle-accurate IRQ behavior.

The original byte request/accept interface, 128-bit architectural
checkpoint and no-interrupt compatibility wrapper remain available.

```sh
bash test.sh
# Optional structural mapping of the full event-aware CPU:
bash synth.sh
```

Architecture reference: [W65C816S datasheet](https://www.wdc65xx.com/wdc/documentation/w65c816s.pdf),
Tables 5-2, 5-3 and 5-7; sections 2.18, 2.21, 7.1, 7.11 and 7.12.
The HDL, Rust reference and RAM test programs are original.

[Study results](RESULTS.md)
