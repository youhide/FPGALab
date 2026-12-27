# 035 · GP mailbox transport — results

The 032 GP probe carries 31 payload bits per acknowledged toggle. The
transport in this study uses three bits for the segment kind and the
remaining 28 bits for its body. The actual console mailbox remains a
32-bit word-addressed bus.

## Protocol

| Kind | Body | Action |
|---|---|---|
| 0 READ | 6-bit word address | One bus read; return low 16 bits, cache high half |
| 1 WRITE_LO | 6-bit word address + 16-bit low half | Stage address and low half, no bus request |
| 2 WRITE_HI | 16-bit high half | Complete staged data and issue one bus write |
| 3 READ_HI | zero | Return cached high half, without another bus read |
| 4 ABORT | zero | Discard partial write and cached read |

Other body bits must be zero. The acknowledgment returns a three-bit code:
0 success, 1 bus error, 2 malformed segment, 3 invalid state. Reserved
response bits are zero. A request must hold its payload stable through the
acknowledgment; an unchanged toggle is never a second operation. A reset
aligns the toggle phase and clears staging/cache; the existing mailbox
sequence protocol remains responsible for recovering command-level
uncertain completion. No transport guarantee is made across a reset
that interrupts an already accepted bus write.

![Segmented GP transport and exact bus behavior](evidence.svg)

## Unit simulation

335 acknowledged GP segments produced exactly 64 bus reads and 64 bus
writes; 289 bus-stall cycles were exercised. The test verifies the exact
returned data, stable requests under backpressure, no second bus operation
for held retries or cached upper reads, malformed requests and bus errors,
abort semantics, and reset while a low-half write is staged.

## Integrated Rust / RTL network simulation

The original Rust UDP peers and mailbox driver communicate with
two instances of the real pooled RTL console (using the 030 CPU). The
test harness converts their existing read/write requests into actual GP
segments and validates exactly one physical-model bus handshake per
logical transaction. No handcrafted CPU state is inserted.

Measured run:

| Quantity | Total |
|---|---:|
| Acknowledged GP segments | 10,892 |
| RTL mailbox reads | 4,746 |
| RTL mailbox writes | 700 |
| Exact state checkpoints | 12 |
| Exact RAM words | 49,152 |
| Exact confirmed pixels | 230,400 |
| Exact PCM samples | 7,168 |
| Dropped network packets | 368 |
| MMIO retry attempts | 283 |

The peer scheduling and retry totals are measured from a single run and
may vary. The correctness oracle and final state comparisons are invariant.

The true HPS primitive, physical CDC constraints, ARM memory mapping and
driver remain separate from this simulation. The transport uses a
bundled-data contract, not a physical asynchronous qualification. No actual
ARM or MiSTer hardware was accessed or programmed.
