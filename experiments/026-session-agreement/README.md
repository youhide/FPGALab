# Experiment 026 · Session Agreement

**Question:** Can independently starting input-only peers refuse incompatible builds and stale traffic from old matches before modifying the rollback timeline?

![Session admission and epoch isolation](architecture.svg)

Study 019 uses a short, caller-provided numeric session identifier. This experiment wraps its existing packet codec and bounded input window in an explicit compatibility gate. It does not modify the historical study.

- Each peer supplies a manifest (32-byte artifact identity, frame limit, rollback window, and 128-bit initial state) and a unique nonzero 128-bit attempt nonce.
- The fixed-width HELLO advertises the manifest and nonce. A compatible HELLO receives a READY that echoes that nonce. HELLO alone does not latch or open a session.
- Each peer opens independently only after a matching READY echoes its own current nonce. Both ordered nonces then bind the input packet envelope. Wrong roles, malformed lengths, incompatible manifests and old envelopes do not reach the input window.
- The test driver continues advertising HELLO after local admission; otherwise a lost READY could strand the other peer. Production code would need separate bounded retransmission and timeout policy, including handling restart and disconnect explicitly.

The artifact identity and nonce are supplied by the caller; the included run uses fixed public test values, not artifact hashing or random nonce generation. This is an **accidental epoch-isolation and compatibility check, not peer authentication, integrity protection or encryption**. It does not resist a malicious endpoint able to observe/forge the current nonce pair. An authenticated transport and secure nonce source remain requirements for Internet use.

## Repeat the experiment

```sh
bash test.sh
```

The Rust test application drives two connected UDP sockets on localhost through a deterministic round-based, fault-injecting scheduler. It reuses the Study 019 input window and Study 001 software Rally timeline. It includes old-session input datagrams at intervals, asymmetric stepping, delay/loss/duplication and a separately mismatched artifact scenario. All compatible final states must agree with an uninterrupted reference run; an incompatible session must never advance any frame. No physical board or live RTL is used in this particular experiment.

[Measured results](RESULTS.md).
