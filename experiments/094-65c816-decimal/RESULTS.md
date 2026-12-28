# 094 · 65C816 packed-decimal arithmetic — results

![Packed-decimal pipeline and differential verification](evidence.svg)

## Independent verification

Decimal ADC and SBC now retire through the shared immediate/memory
ALU rather than trapping. The original RTL uses a complemented
operand for subtraction and a per-digit correction stage; the local
Rust reference independently computes signed digit differences and
borrows. The two implementations agree on the complete byte
operand/carry space in both native and emulation 8-bit modes, as well
as 65,536 deterministic native 16-bit vectors (mixed valid and
arbitrary nibbles). Prior instruction and memory-address cases are
retained.

| Local differential check | Observed |
|---|---:|
| Prior vectors retained | 378,848 |
| Added exhaustive 8-bit ADC/SBC vectors | 524,288 |
| Added 16-bit decimal vectors | 65,536 |
| Total distinct vectors | 968,672 |
| Two bus-wait schedules | 1,937,344 executions |
| Accepted reads / writes | 4,673,878 / 258,376 |
| Stalled cycles rejecting restore | 9,865,385 |
| Total checked abstract bus cycles | 14,797,639 |
| Explicit traps (other remaining restrictions) | 18,045 vectors |
| Architectural / abstract transaction mismatches | 0 |

The real-memory ALU test now executes a decimal ADC after SED; both
restore schedules produce A=1756 and P=08 from the preceding state.
All prior directed interrupt, address, indirect, RMW, extended-stack,
block transfer, wait/stop and composite checkpoint tests pass.

## Independent external corpus

The four files from SingleStepTests/65816 at
`307c63f5673c8c6b861c52f71ddb89212a227480` are verified by SHA-256
before conversion. All rows are included. The external generator
initializes a noncanonical high stack byte on 19,928 emulation-mode
cases; only the initial stack representation is normalized to page
one. Final states are compared without modification. All initial
and final RAM maps are identical for these instructions; fetched
bytes come from those maps, not from the local arithmetic model.
No external cycle traces are used as a timing oracle.

| External corpus group | Distinct states |
|---|---:|
| Decimal ADC 8-bit / 16-bit | 7,395 / 2,548 |
| Decimal SBC 8-bit / 16-bit | 7,553 / 2,474 |
| Decimal cases containing invalid packed digit(s) | 17,450 (subset) |
| Binary cases | 20,030 |
| Total cases | 40,000 |
| Two bus-wait schedules | 80,000 executions |
| Accepted reads / writes | 180,220 / 0 |
| Stalled cycles rejecting restore | 360,466 |
| Complete final-state or transaction mismatches | 0 |

This supplies independent architectural evidence for the immediate
ADC/SBC modes, not external validation of every memory addressing
variant or timing-sensitive behavior. Local vectors and the actual
RAM test cover the shared decimal arithmetic on memory operands.

## Regression and structural mapping

The unchanged Study 090 frame workload passes using the new CPU:
32 divergent pointer/event/RAM groups, 128 corrections, 320
historical frames and 131,072 verified RAM words. Both live two-peer
UDP scenarios converge, with 82 combined corrections, 180 drops,
175 duplicates and 646 reordered deliveries; all four peers remain
within the four-frame window. The integrated workload is binary,
so this regression is evidence of compatibility rather than
decimal game execution.

Yosys Cyclone V structural mapping passed with 3,469 ALUTs and 310
FFs (+219 ALUTs vs Study 093, no additional FFs). It is neither
placed nor routed and does not predict achievable clock frequency.

## Limits

The existing 256-value decoder matrix remains intact. Bank-end data
and pointer restrictions, restricted emulation long call/return
and block-move modes, nonzero-PBR indexed-indirect control,
physical cycle/pin timing, asynchronous ABORT and complete console
peripherals remain outside this study. No RBF is produced or loaded;
this is not complete CPU/console conformance or physical qualification.
