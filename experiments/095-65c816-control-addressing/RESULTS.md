# 095 · 65C816 control addresses and extended stack — results

![Program-bank pointers and emulation stack evidence](evidence.svg)

## Expanded control semantics

| Instruction | New verified behavior |
|---|---|
| JSL / RTL | Native and emulation, full intermediate stack address, canonical S on retirement |
| JMP (abs,X) / JSR (abs,X) | Pointers in PBR, within-bank address wrap |
| JMP (abs) / JML [abs] | Bank-zero pointer including 16-bit boundary wrap |
| JSR (abs,X) | Stack push occurs between low and high operand fetches; pointer reads observe the writes |

Narrow emulation stack operations retain their original wrap
policy. Hardware interrupt entry after an extended stack operation
continues to use the interrupt's own policy. No checkpoint or
interrupt is accepted mid-instruction.

## Local differential and actual RAM

Six operations × eight E/M/X combinations × 1,024 deterministic
vectors cover random registers, PC and pointer bank boundaries and
stack-page crossings.

| Local differential check | Observed |
|---|---:|
| Distinct vectors | 49,152 |
| Executions under two bus-wait schedules | 98,304 |
| Meaningful byte reads / writes | 475,136 / 81,920 |
| Stalled cycles rejecting restore | 1,114,107 |
| Total checked bus cycles | 1,671,163 |
| Architectural or byte transaction mismatches | 0 |

The mutable RAM test exercises two explicit JSR aliases. In native
mode, the newly pushed return-address high byte overwrites the
unfetched high operand; the target then uses the changed high byte.
In emulation mode, both pushed bytes overlap the pointer table and
resolve the new target. Both cases repeat from restored checkpoints
under different bus-wait schedules (eight actual stack writes).
Prior directed interrupt, address, indirect, decimal ALU, RMW,
extended-stack, scheduler and composite checkpoint tests pass.

## External corpus

Ten pinned SingleStepTests/65816 files at
`307c63f5673c8c6b861c52f71ddb89212a227480` include all ten thousand
rows per file. Normalize only the initial emulation S high byte
(59,786 instances), as in Study 094. External null/dummy cycles
are excluded. The converter first replays external meaningful
reads/writes against the initial sparse RAM map; every read must
match available memory and the resulting map must exactly equal
the external final RAM. The RTL then matches every substantive
byte transaction and full final register state.

| Corpus group | Observed |
|---|---:|
| Distinct cases | 100,000 |
| Indexed control cases in nonzero PBR | 39,840 |
| Emulation cases with cross-page stack byte transactions | 218 |
| Pointer reads wrapping at FFFF | 5 cases |
| External dummy cycles excluded | 70,000 |
| Executions under two bus-wait schedules | 200,000 |
| Meaningful reads / writes | 1,000,000 / 140,000 |
| Stalled cycles rejecting restore | 2,280,000 |
| Complete register-state or meaningful access mismatches | 0 |

No external row aliases a read with an earlier stack write, which
is why the separate directed mutable RAM tests are important.
These results do not assert physical cycle counts, pin signals
or dummy cycles.

## Integrated regression and structural synthesis

The existing rollback frame fixture passes with 128 corrections,
320 historical frames, 131,072 RAM words and preserved pending
events on faults. Both impaired UDP peers converge in each scenario
(73 total corrections, 208 drops, 216 duplicates and 857 reordered
deliveries; bounded four-frame window). The workload does not use
the new control operations; this is compatibility regression.

Cyclone V structural mapping: 3,405 ALUTs, 310 FFs. Compared with
Study 094, the net change is 64 fewer ALUTs and no additional FFs.
No timed routing or physical test was performed.

Remaining restrictions include bank-end data and data-pointer
addressing, some emulation direct-indirect cases, emulation and
8-bit-index block moves, cycle/pin timing, ABORT and complete
console peripherals. This is not a qualified RBF or full ISA
conformance.
