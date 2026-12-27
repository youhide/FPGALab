# 073 · 65C816 instruction foundation — results

![Instruction retirement, replay and mapping evidence](evidence.svg)

## Independent execution fixture

The original RTL executes instruction fetches and operand/data
transactions using an abstract byte bus. The separate Rust reference
model produces 12,800 deterministic instruction vectors across 32
encodings: 30 implemented encoding paths and two deliberately
unsupported encodings. It randomizes architectural state, native and
emulation modes, accumulator/index widths, branch flags, data banks,
and PC wrap boundaries. The model emits the ordered byte transactions
and expected architectural state; it never imports RTL or ROM data.

| Check | Observed |
|---|---:|
| Distinct instruction vectors | 12,800 |
| Repeated executions under varied wait states | 25,600 |
| Explicit traps per vector pass | 1,058 |
| Verified read transactions | 52,640 |
| Verified write transactions | 2,048 |
| Busy restore attempts rejected | 109,378 |
| Total observed bus cycles | 164,066 |
| State or byte-bus divergences | 0 |

The fixture also checks the actual reset vector fetch addresses,
canonical mode/status invariants, zero side effects on an invalid
restore, and the high accumulator byte surviving an 8-bit load.

The repeated-vector stall offset was corrected during study 076 so the two passes use genuinely different wait schedules. The updated counts above reflect the rerun against the unchanged 073 CPU.

## Real simulated program memory

A locally authored program enters native mode, switches to 16-bit
register widths, runs a three-iteration memory increment loop,
jumps across the program bank, and writes an 8-bit value into another
bank. An explicit saved-register checkpoint and manually restored
touched RAM bytes let the test replay the 23-instruction suffix under
different memory wait states.

The result is the same 128-bit checkpoint
`00a401009009000001ff000000001280`, with RAM word `1237` and the
bank-2 byte `80`. The complete fixture commits 16 byte writes. This
is a real memory program trace, not automatic memory undo yet.

## Offline technology mapping

Yosys Cyclone V mapping passed its structural checks: 768 ALUT
cells (including arithmetic cells) and 207 flip-flops.
The wide buses are direct test-module ports; no board integration,
placement, timing or clock-rate claim is made by this synthesis
result. See [synthesis.json](synthesis.json).

## Scope

Reset register initialization is a deterministic laboratory
convention. The modeled instruction-level byte bus intentionally
omits internal/dummy cycles, interrupt sequencing, precise arbitration,
stack instructions, decimal arithmetic, and most encodings/addressing
modes. Word data accesses at a bank boundary intentionally trap until
their exact semantics are independently covered. A checkpoint is valid
only at an instruction boundary and does not include external memory
or peripheral state. No complete SNES compatibility, commercial-game
execution or hardware validation is claimed.
