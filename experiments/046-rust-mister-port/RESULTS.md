# 046 · Rust MiSTer extension port — results

![Rust UIO framing and the pinned framework interface](evidence.svg)

The 037 GP driver now uses the Rust 046 core-extension codec. The codec
checks the extension identity and revision, sends two 16-bit words for a
32-bit GP publication, and takes an atomic two-word GP response snapshot.
It rejects invalid extension replies or mismatched identity. Uncertain
receipts return to the existing GP driver, which retries the same raw phase
and payload.

Five Rust unit cases passed: exact raw word encoding, refusal of ordinary
framework replies, identical retry publication, busy rejection and invalid
read-response prefix. The end-to-end simulation drives the actual prepared
045 console with a raw 16-bit transaction harness. In the optional test
the real pinned upstream hps_io RTL is used, not its behavioral stub.

| Measured actual-hps_io run | Count |
|---|---:|
| Real mailbox commands | 12 |
| UIO frames | 55,113 |
| RTL mailbox reads | 8,867 |
| RTL mailbox writes | 48 |
| Uncertain extension receipts recovered | 3,241 |

Four advances, three corrections, four confirmations and one render
produced the exact corrected snapshot from the independent CPU reference.
The high number of reads is a specific throughput weakness: the existing
driver polls while confirmed audio waits for its nominal sample cadence.
Reducing unnecessary polls is a useful host-level optimization; do not
remove sample pacing to make the benchmark look faster.

The WordTransaction interface still needs an exclusive host/platform
implementation. It does not access real memory-mapped I/O, modify the
MiSTer system, or guarantee coexistence with a separately running bus owner.
