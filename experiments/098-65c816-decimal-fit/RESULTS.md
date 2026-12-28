# 098 · 65C816 decimal lookahead and autonomous routing — results

![Measured timing before and after decimal carry lookahead](evidence.svg)

## Why the original path failed

The autonomous diagnostic now executes a real decimal addition
on every forward/replayed frame: 1999 + 1 → 2000 sets D before
the pointer load/store and RMW workload. The Study 097 serial
digit correction CPU passed simulation, but the open route
failed the unchanged 50 MHz constraint. The critical path ran
through the serial decimal digit sums, correction and carry
propagation from the architectural accumulator to its writeback.

Calculate each raw nibble sum in parallel. For decimal ADC, a
sum of at least ten generates carry and nine propagates the
incoming carry. For complemented SBC, those boundaries are
sixteen and fifteen respectively. The explicit prefix produces
all digit carry values independently of correction; each digit
then adjusts its own result. This removes the carry dependency
through the correction chain without adding a pipeline step or
altering checkpoint layout.

## Functional results

| CPU and proof | Observed |
|---|---:|
| Exhaustive digit carry truth-table rows | 1,024 |
| Four-digit prefix-state combinations | 162 |
| Retained architectural vectors | 968,672 |
| Complete executions under two bus-wait schedules | 1,937,344 |
| Accepted reads / writes | 4,765,332 / 273,300 |
| Busy restore refusals | 10,078,725 |
| Unexpected architectural or abstract transaction mismatches | 0 |
| Independent ADC/SBC immediate records | 40,000 |
| Independent records executed twice | 80,000 |
| External invalid-digit decimal rows | 17,450 |
| External architectural mismatches | 0 |

The local Rust reference and pinned Study 094 corpus data are
unchanged. All 1,026 local explicit refusal vectors are classified by the
initial state and two-byte fetch: each is the same disputed
unaligned emulation indirect-X pointer page end, across the
eight opcodes which share this addressing mode. Directed actual RAM ALU cases pass
(including a memory ADC after SED). The corpus is not cycle-timing
evidence.

The autonomous frame test runs twice from reset: per run, 114
decimal direct-page setup checks, 74 commands, 66 publications,
8 expected refusals, 34 forward frames and 32 correction commands.
It verifies 31 IRQ and 32 NMI services, final frame/checkpoint and
RAM contents; the deliberate bad oracle fails. The frame output
never exposes intermediate speculative state. Both good runs
complete in 99,812 clocks. The new decimal computation does not
introduce additional RAM writes, so the existing two-page
live mutation bound and MAX_WRITES=22 remain unchanged.

## Route evidence

Same source-built toolchain, target 5CSEBA6U23I7, seed 1 and
50 MHz constraint. No timing exceptions or lowered target.

| Path | Placement model | Routed model | Final signoff model | Process / acceptance |
|---|---:|---:|---:|---|
| Serial correction baseline | 56.52 MHz | 42.57 MHz | 42.89 MHz | exit 1 / rejected |
| Parallel carry lookahead | 74.79 MHz | 56.37 MHz | 54.32 MHz | exit 0 / accepted offline |

Final modeled frequency increases 26.65%, with 8.64% headroom
above the 50 MHz constraint (approximately 1.59 ns slack against
a 20 ns period in the model). The routed candidate uses 6,344
COMB (vs 6,372), 1,893 FF and 17 M10K; the latter counts are
unchanged. The rejected baseline produces no accepted RBF.

The accepted isolated candidate's RBF SHA-256 is:

```
32030d3abe15ee584f0ed428cd20342f989317997cf16d31ac98f4d9b820bda8
```

The mapped JSON SHA-256 is
`112d1a9dc0c808a38529a7dfd0a15856c615dbadcf55847a48d8fe94f587649d`.
A separate synthesis and full route repeated all three timing samples
exactly and generated a byte-identical mapped JSON and RBF
(verified with both SHA-256 and comparison). Neither binary nor
netlist is committed. An accepted model is not
evidence that the device can be safely programmed.

## Qualification boundary

The original 65C816 decoder reaches all byte values with tested
architecture-level arithmetic and most addressing modes. The
disputed unaligned emulation (dp,X) pointer edge remains explicitly
refused. The CPU is not pin/cycle-accurate, does not model ABORT or
full asynchronous event timing, and is not a complete SNES with
PPU, APU, DMA, cartridge/peripheral timing and shared bus scheduling.

The placed-and-routed circuit is an isolated diagnostic using the
existing bounded memory, not the complete MiSTer project. Full
vendor/fitting/clock-domain/I/O qualification in Study 080, physical
power and electrical review, and actual board validation remain
separate gates. No hardware has been accessed or programmed.
