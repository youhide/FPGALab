# 089 · 65C816 read-modify-write and memory tests

![Shared read-modify-write path](evidence.svg)

The CPU adds accumulator shifts and rotates, memory shifts, rotates,
increment/decrement, TSB/TRB, memory BIT and memory CPX/CPY. The
existing effective-address path is shared with memory ALU operations.

In the instruction-level byte bus, a memory modification first accepts
the entire operand, computes its result and writes it back. Native
16-bit modifications issue high then low result bytes. The controller
does not allow checkpoint restore until retirement. Dummy cycles and
pin-level memory lock/timing are not modeled.

The 40 new paths bring the implemented decoding subset to 238 of 256
encodings. Width and flag handling, real RAM writes, actual memory
fault isolation and the historical rollback workload are tested.

```sh
bash test.sh
# Optional structural mapping:
bash synth.sh
```

Architecture reference: [W65C816S datasheet](https://www.wdc65xx.com/wdc/documentation/w65c816s.pdf),
instruction and opcode tables. This remains a partial instruction-level
CPU, not a complete SNES, cycle-accurate CPU or physical image.

[Study results](RESULTS.md)
