# 073 · 65C816 instruction foundation

The lab now explores the real 65C816 instruction architecture rather
than only the synthetic instruction core in study 010. The Super
Nintendo's CPU is derived from this architecture; this experiment is
a small original, instruction-stepped subset, not an implementation
of the complete SNES system or a pin-compatible processor.

![Instruction and checkpoint architecture](evidence.svg)

The [WDC W65C816S public programming model](https://wdc65xx.com/65xx-chips/w65c816s/16bit/MPU)
describes the 8-bit external data path, 24-bit address space, 16-bit
registers and emulation/native modes. This code is original and uses
no vendor HDL, existing console core, copyrighted game ROM or SDK.

```sh
bash test.sh
# Optional Cyclone V technology mapping:
bash synth.sh
```

The hardware runs one instruction per explicit step, with a stable
byte request under backpressure. At an instruction boundary it exports
a canonical 128-bit checkpoint containing registers, status, bank
registers and the emulation flag; busy or noncanonical restores are
rejected. Memory itself must be checkpointed separately.

The subset covers mode/status operations, immediate load and binary
arithmetic/logic, index increment/decrement, five short branches,
absolute/banked jump and absolute/long accumulator loads/stores.
Decimal ADC, unverified word access across a bank boundary and
unsupported encodings trap explicitly. Interrupts, stack operations,
DMA, complete addressing modes and physical cycle accuracy remain open.

[Study results](RESULTS.md)
