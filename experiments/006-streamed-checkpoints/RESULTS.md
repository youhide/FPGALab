# Study 006 · Atomic word-streamed checkpoint storage

![Measured results from the documented experiment](results-evidence.svg)

## Hypothesis

A single shared staging bank can make full checkpoint replacement atomic in a narrow, acknowledged word interface. If a transfer is interrupted or fails, the old checkpoint remains reachable through its unchanged logical mapping.

## Method

![Experiment architecture](architecture.svg)

- Linux x86-64, Icarus Verilog 12.0.
- Four logical slots, 4,096 32-bit words per snapshot (16 KiB); five physical banks (80 KiB simulated backing storage). External memory deliberately delays readiness and responses.
- Save and read distinct deterministic 32-bit patterns for all slots. Overwrite selected slots, verify neighbors, and require exact tag and word values on complete readback.
- Abort a partial save with a word request in flight. Inject an error at word 137 of a replacement and repeat with an error at the final word, then abort another replacement during acknowledgment of its final word. Read the old checkpoint each time.
- Inject a read error and abort another read; verify successful retries and subsequent writes. Reset metadata and reject reads of invalid logical slots.
- Assert request stability during memory backpressure, output stability while the consumer stalls, legal memory addresses, and the non-aliasing invariant (each logical slot has a distinct physical bank, and none maps to the staging bank).
- Do not treat an incomplete read stream as a successful restore.

## Results — 2026-12-26

| Measure | Result |
|---|---:|
| Successful save/load commands | 23 |
| Rejected or aborted commands | 8 |
| Accepted memory writes | 37,195 |
| Accepted memory reads | 65,686 |
| Streamed output words checked | 65,684 |
| Streamed output bytes checked | 262,736 |
| Memory request backpressure cycles | 102,796 |
| Completed checkpoint size | 16,384 bytes |
| Logical capacity | 65,536 bytes |
| Simulated backing capacity | 81,920 bytes |
| Partial/final-word write error and cancellation preserved prior snapshot | Passed |
| Bank aliasing, out-of-range memory requests or unstable payload violations | 0 observed |

The 16 KiB staging overhead is 25% for four logical slots. For a hypothetical 32-slot configuration of the same checkpoint size, the architecture would use one extra bank (3.125% overhead), assuming sufficient external memory. That configuration was not tested here.

## Interpretation

The result supports the atomic mapping/storage architecture for fixed-size streamed snapshots and the tested fault schedule. It does not yet prove real FPGA resource use, DDR burst throughput, atomic restoration of a complete console, or real-time rollback using these larger checkpoints. Cancellation and memory errors preserve the committed mapping; they cannot repair a memory device that silently returns incorrect data. Integration should define integrity checking and end-to-end validation before claiming hardware readiness.
