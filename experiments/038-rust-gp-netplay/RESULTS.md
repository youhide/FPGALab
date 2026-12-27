# 038 · Rust GP netplay — results

![Two independent Rust GP codecs driving two RTL consoles](evidence.svg)

Two independent 037 Rust GP codecs drive two live RTL instances of the
pooled console with the 030 CPU. The existing 019 UDP scheduler, prediction,
rollback and exact oracle run unchanged; only the simulator transport module
is replaced. Each Rust host encodes raw GP words and recovers its own
toggle/acknowledgment receipts. The HDL harness only accepts raw words and
provides read-only test diagnostics.

## Measured end-to-end trial

| Quantity | Total |
|---|---:|
| Acknowledged raw GP segments | 9,980 |
| Exact RTL mailbox reads | 4,308 |
| Exact RTL mailbox writes | 682 |
| Uncertain raw port receipts recovered | 2,134 |
| Independent mailbox-level retries | 285 |
| Dropped UDP datagrams | 349 |
| Exact checkpoints | 12 |
| Exact RAM words | 49,152 |
| Exact confirmed pixels | 230,400 |
| Exact PCM samples | 7,168 |

Each peer observed exactly two GP segments per logical mailbox operation.
The original network harness also checks the four-frame speculation and
unacknowledged-command bounds; neither peer exceeded either limit.
The test compares actual RTL state and output with the independent reference
at all twelve checkpoints, not just at the final frame.

This trial uses three distinct fault surfaces: UDP loss/reordering,
mailbox-level uncertain acceptance, and uncertain raw GP receipts. Counts
vary with host scheduling; the reference comparisons, bounds, and no-extra-
bus-transfer assertions are invariants.

No real HPS registers are accessed. The raw-port model assumes the agreed
bundled-data timing contract, and does not model metastability. This is
not a physical MiSTer netplay release.
