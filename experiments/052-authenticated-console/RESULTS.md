# 052 · Authenticated console netplay — results

![Authenticated network fault scenarios](evidence.svg)

## Method

The 019 oracle, mailbox fault schedules, independent host pacing and
checkpoint comparisons are retained. The 038 GP transport is shared.
Only the network admission boundary and a fixture-specific relay injection
are changed. The setup exchanges authenticated HELLO/READY messages over
actual UDP sockets for two consecutive epochs. During gameplay the relay
delivers genuine packets subject to loss, delay and duplication while
injecting a modified authentication tag and a valid old-epoch envelope
every fifth ingress, even during the blackout. The relay inspects cleartext
input frame numbers only to schedule the test blackout and does not need
the key. Authentication is checked before the peer window or liveness
timer changes.

## Representative Linux run

| Scenario | Injected bad/stale | Rejected at receiver | Injected during blackout | Exact checkpoints |
|---|---:|---:|---:|---:|
| Normal | 710 | 567 | 0 | 12 |
| 1.5-second legitimate traffic loss | 796 | 796 | 512 | 12 |
| Permanent legitimate traffic loss | 1,302 | 1,272 | 1,100 | 4 |

The receiver count includes only actually processed datagrams; local
socket queues may drop packets or retain unread traffic when the run
ends. Counts depend on Linux scheduling. No assertion assumes an exact
delivery ratio. The reference comparison does not depend on wall-clock
timing.

Across three scenarios, 28 captured checkpoints matched the independent
Rust oracle, including 114,688 RAM words, 537,600 raster pixels and
17,152 PCM samples. The history stayed within four frames. Both peers
completed the normal and recovering runs at frame 24. During the
recovering blackout neither core stepped after the first second.

In the permanent-loss run both peers stopped at the idle deadline:
the blackout began at 2,115 ms; peers aborted at 5,137 and 5,117 ms
(3,022 and 3,002 ms later), despite hostile datagrams continuing to arrive.
They retained exactly the confirmed frame-8 checkpoints and did not
advance after abort. No forged/stale datagram could extend the idle
deadline or change the confirmed reference output.

## Limits

The control exchange is a reliable loopback fixture prior to gameplay,
not a production handshake with loss recovery. Manifest identities,
test keys and nonce bytes are fixtures; no actual key exchange or
identity service is implemented. This is neither encryption nor a
denial-of-service resistance claim. A production deployment needs
fresh independent secrets, unpredictable nonces, secure provisioning,
authenticated peer identity and bounded handshake retries. Honest peers
can still send bad input; mutual MAC possession is not anti-cheat.
The RTL is simulated; no board or physical network interface was used.
