# 076 · 65C816 stack and subroutine foundation

The instruction-stepped 65C816 subset from 073 gains stack and
subroutine operations, widening its implemented encoding paths from
30 to 42. The original byte request/accept interface and 128-bit
instruction-boundary checkpoint remain unchanged.

![Nested call, stack and replay evidence](evidence.svg)

The implementation uses the public
[W65C816S datasheet](https://www.wdc65xx.com/wdc/documentation/w65c816s.pdf)
(sections 2.11, 7.1 and 7.20, Tables 5-5 and 5-7) as the architectural
reference. All HDL, reference code and test programs are original.
No proprietary ROM, CPU HDL or SDK was imported.

```sh
bash test.sh
# Optional Yosys Cyclone V mapping:
bash synth.sh
```

The new opcodes cover accumulator/index/status push and pull, near
call/return in either mode and long call/return in native mode.
Byte transfers preserve the specified push/pull order and respect
backpressure. Emulation-mode JSL/RTL deliberately trap before
any stack mutation because their exceptional stack addressing needs
a separate implementation and independent coverage.

A locally authored program calls a same-bank routine, saves registers,
calls a second bank, clobbers registers, returns and restores them.
The fixture replays from a CPU checkpoint with manually restored
stack RAM. The previous 074/075 replay/autotest also runs against
the new CPU to establish interface compatibility.

[Study results](RESULTS.md)
