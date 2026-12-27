# 037 · Rust GP port driver — results

![Rust codec and real simulated console mailbox](evidence.svg)

## Transport contract

The Rust codec implements the existing mailbox bus trait with segmented
READ/READ_HI and WRITE_LO/WRITE_HI transactions. A port establishes payload
before toggling request and holds both through acknowledgment. Physical
timing is the future port implementation's responsibility.

The codec attaches only to a caller-established quiescent session, checks
the reset response baseline and changes its phase only on a matching ACK.
An uncertain publish retries the identical raw word; an uncertain observe
continues polling. If bounded attempts are exhausted or a reset/protocol
error occurs, the instance is poisoned. It does not allow the outer driver
to restart a half-completed transaction with a fresh toggle.

A zero baseline is necessary but not sufficient to prove an unknown live
port is quiescent. Coordinated session reset remains required.

## Tests

Seven Rust tests passed:

- Uncertain publish and observation retry the same phase and payload.
- Bounded timeout poisons the session rather than issuing a new operation.
- Reset during a split write poisons the session.
- Out-of-range address is rejected before any transport request.
- Reserved response bits poison the session.
- Explicit bus error consumes its acknowledged segment without poisoning.
- A nonbaseline response is rejected when attaching.

The integration test sends raw requests from Rust to the behavioral HPS
port in a live Icarus process. Unlike 035, the simulation harness does not
interpret or construct GP segment types; the Rust implementation does.

The existing mailbox driver executed 12 commands: four advances, three
corrections, four confirmations and one render. The final 256-bit
register snapshot matched the independently derived corrected state from
013 at frame 4.

| Measured result | Count |
|---|---:|
| Acknowledged raw GP segments | 1,060 |
| RTL mailbox reads | 482 |
| RTL mailbox writes | 48 |
| Injected uncertain port receipts/observations recovered | 225 |
| End-to-end mailbox commands | 12 |

The real transport observed exactly two segments per 530 logical bus
operations. The simulator injects uncertainty in the host receipts, after
publishing a request, and in response observation. Repeated raw words
do not generate duplicate mailbox bus transactions. The tests do not
claim cross-reset command recovery without re-establishing a session.

No physical HPS access or ARM hardware driver has been deployed.
