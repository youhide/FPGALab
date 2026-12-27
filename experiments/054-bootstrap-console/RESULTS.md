# 054 · Bootstrap and authenticated console — results

![Native and ARM authenticated console verification](evidence.svg)

## Method

Reuse the exact 052 gameplay and oracle harness, changing the wire setup
to use 053's bounded session bootstrap. A fresh OS-generated secret is
shared locally by the fixture; random nonces identify successive
epochs. The test deliberately reuses the secret across two epochs to
check old-epoch rejection; real provisioning should establish separate
session keys. The manifest includes SHA-256 of the compiled simulator
artifact used by both workers. The initial-state field is a common
fixture value, not a measured digest of restored hardware state. Two
HELLO/READY/proof exchanges traverse actual UDP sockets with deterministic
virtual timing, loss, duplication and reordering, then mutual readiness
is asserted before starting the existing RTL gameplay fixture.

Every run's two epochs both completed at 450 ms virtual time, with
42 generated controls/proofs, 22 dropped, 22 delivered and six duplicate
deliveries scheduled. The count of delivered messages includes
duplicates; the fixture clears pending relay messages after both peers
are established. This is not a gameplay startup latency measurement.
The controlled test transition is not a production distributed barrier.

## Representative verification

| Host | Scenario | Rejected invalid/stale datagrams | Exact checkpoints |
|---|---|---:|---:|
| Native x86-64 | Normal | 440 | 12 |
| Native x86-64 | Recovery | 808 | 12 |
| Native x86-64 | Abort | 1,217 | 4 |
| ARMv7 emulated Linux | Normal | 320 | 12 |
| ARMv7 emulated Linux | Recovery | 908 | 12 |
| ARMv7 emulated Linux | Abort | 935 | 3 |

The ARM executable was cross-built with the official Rust
`armv7-unknown-linux-musleabihf` target, using Rust 1.103.0-nightly and
QEMU 10.0.13 Cortex-A9 user-mode emulation. The simulator subprocesses
were native executables. Thus only the Rust host executes ARM instructions.
The same oracle validated both native and ARM runs.

Overall, 55 exact observed checkpoints compared 225,280 RAM words,
1,056,000 pixels and 33,664 PCM samples. 4,628 processed forged or
old-epoch datagrams were rejected before input admission. Normal and
recovery peers completed frame 24; permanent outages aborted near the
3-second idle deadline while hostile traffic continued. No core stepped
after local abort or beyond the four-frame window. The ARM abort can
leave peers at different confirmation boundaries (8 and 7 here);
only already captured confirmed checkpoints are compared, and the
fixture does not claim final mutual convergence after permanent abort.

## Limits

This validates the bootstrap component on both host instruction sets
and the existing live-RTL fault tests. It does not validate physical
MiSTer networking, secure key exchange/storage, a full production game
owner, encryption, or relay availability under adversarial flooding.
Actual deployment must keep dispatching control retries alongside
game traffic and bind the actual initial-state identity. Complete
MiSTer framework fitting and electrical checks remain separate
qualification gates. No board has been accessed or programmed.
