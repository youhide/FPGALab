# 053 · Session bootstrap — results

![Measured session startup tests](evidence.svg)

## Design

The 051 gate authenticates HELLO/READY and input datagrams. This layer
adds 100 ms retry pacing and a 5 second monotonic opening deadline.
The local gate must open and receive an authenticated current-epoch
empty-input/zero-ack proof before the owner may obtain a gameplay gate.
An established endpoint continues answering HELLOs so the other side
can recover a lost final proof. Receipt of a proof itself generates no
response. Once locally established, the periodic handshake sender stops.
Gameplay liveness and window admission are separate responsibilities.

## Verification

| Check | Result |
|---|---|
| Rust tests | 5 passed |
| OS CSPRNG fixture | 64 nonzero distinct secrets and 64 nonzero distinct nonces observed |
| Wrong shared key | 100 control sends total; both expired at 5,000 ms |
| Backward supplied clock | Terminal rejection |
| Asymmetric lost final proof | Established peer replied to retry; both completed |
| Real loopback sockets with virtual timing, loss and reordering | 29 generated, 12 dropped, 17 delivered; both established at 660 ms virtual time |

The loopback fixture delays and reorders deliveries and withholds one
direction's early HELLOs. The final input sealed by one endpoint opens
at the other. Its virtual time is a deterministic schedule, **not**
a measured network latency or benchmark. Unmatched secrets cannot
advance the opening state or extend its deadline. A retry after local
completion does not require restarting the earlier endpoint.

The random-generation check verifies the API path and obvious repeats
on one Linux run; it does not estimate entropy or certify the operating
system RNG. Generation uses the pinned getrandom implementation and
propagates failures without predictable fallback. No secret is printed,
stored or passed on the wire by this experiment.

## Boundaries

This is a bootstrap component, not a service. The owner must securely
provision independent session keys out of band, bind the exact artifact
identity, enforce a monotonic clock, limit unsolicited traffic and
continue consuming application liveness after startup. Both gates may
be open without both endpoints knowing the other endpoint has finished
startup; no finite lossy handshake provides common knowledge. The
established gate may be used only with the existing liveness and bounded
input window, not as proof that a session cannot fail. Do not pass expired
bootstrap objects back into gameplay. No encryption or peer accounts
are implemented. Cross-target and live RTL integration of this startup
component are separate follow-up checks.

No hardware was accessed.
