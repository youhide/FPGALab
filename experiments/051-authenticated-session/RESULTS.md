# 051 · Authenticated session envelope — results

![Measured authentication and admission checks](evidence.svg)

## Hypothesis

Reject forged or corrupted input before it reaches the deterministic
simulation. Authentication belongs at the network boundary, not inside
the core. A correctly authenticated but duplicate input must still obey
the bounded receiver's existing idempotence rules.

## Linux verification

| Check | Observed result |
|---|---:|
| Rust test cases | 8 passed |
| Single-bit changes to 126-byte control envelope | 1,008 rejected |
| Single-bit changes to 86-byte data envelope | 688 rejected |
| Loopback UDP datagrams | 480 |
| Corrupted, truncated or extended UDP envelopes | 288 rejected before admission |
| Legitimate input frames / duplicates | 96 / 96 |
| Confirmed frames | 96 |

An authenticated HELLO does not open a session on its own. A previously
captured READY does not open a fresh epoch. A data envelope from a previous
nonce pair is rejected even when the same key is used in the test.
Wrong-key and reflected messages are rejected, and control/data domains
cannot be interchanged. Verification uses the RustCrypto MAC verifier;
the experiment does not implement its own cryptographic primitive.

For each of 96 sequential frames, the loopback receiver receives five
datagrams: a modified tag, a truncated envelope, an extended envelope,
then the original and one identical retry. Only the two authentic
datagrams reach the existing input window. Exactly one new input is
admitted; the retry is idempotent. Each frame is then locally advanced
and confirmed. This is a host-boundary fixture, not an authenticated
two-RTL-console performance benchmark.

## Boundaries and next steps

The caller must supply a securely provisioned, independent high-entropy
32-byte session secret and fresh unpredictable nonzero 128-bit nonces.
Repeated-byte keys and nonces are deterministic test fixtures only.
A zero key is rejected, but this is not an entropy test. No key exchange,
key storage, encryption, account identity, availability protection or
anti-cheat mechanism is supplied. Anyone who knows the shared secret can
forge either role; new sessions should use distinct keys. Existing
bounded replay handling prevents duplicate input application, not all
network traffic replay or denial of service. The full 038/040 console
network path remains to be integrated and measured with this envelope.

No physical device was accessed.
