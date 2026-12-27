# Study 026 · Session Agreement

![Session admission and epoch isolation](architecture.svg)

## Observed Linux runs

Three compatible sessions accepted exactly 96 frames per peer, with no final state mismatch. An incompatible artifact identity resulted in zero admitted peers and zero frames advanced. The underlying gameplay packets still carry only input and acknowledgement information; the outer envelope binds the two fresh attempt identities.

| Seed | Rounds | Dropped datagrams | Added duplicates | Delivered datagrams | Rejected envelopes/control | Predictions | Corrections | Peak speculative frames (A/B) |
|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 11 | 210 | 193 | 113 | 1217 | 35 | 102 | 94 | 4 / 1 |
| 29 | 204 | 197 | 110 | 1186 | 34 | 106 | 91 | 4 / 3 |
| 71 | 203 | 178 | 122 | 1177 | 36 | 106 | 95 | 4 / 1 |

Totals: 576 peer-frames, 568 dropped datagrams, 345 introduced duplicates, 3,580 delivered datagrams, 105 rejections, and 280 timeline corrections. The final canonical state in all six peer executions and the direct reference was `00000000000001002c40303000000060`.

The incompatible run (seed 17) lasted 101 rounds, rejecting 68 incompatible control messages and 16 stale envelopes. Neither peer opened; both timelines remained at frame zero.

## Negative controls

Four unit tests exercise the following conditions:

- HELLO does not admit gameplay; payload before the local READY is refused.
- Every one of the 56 manifest bytes is individually changed and refused; invalid local role, zero nonce and unsupported rollback-window configuration cannot be constructed.
- A READY from an old attempt, stale data, and a conflicting peer nonce are refused without opening or replacing an active session; repeated valid READY is idempotent.
- Every truncated control and data length is rejected, as is every single-byte change to the outer data magic or nonce pair, wrong direction and invalid sender.

Wire sizes: 94 bytes for control; 54 bytes for the data envelope (36-byte outer header plus the original 18-byte input packet). The latter adds 36 bytes per datagram. This favors exact epoch identity over a small truncated session hash. The test fixture does not hash a physical build or derive truly random nonces; the nonce freshness contract must be fulfilled by a future real host. The state identity is for the compact Rally demonstration, not a complete console's large snapshot.

[Raw deterministic run](measured-run.txt). Round counts are scheduler iterations, not wall-clock latency or FPS. These results are software-only, not hardware or adversarial network security verification.
