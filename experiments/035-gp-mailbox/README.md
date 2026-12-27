# 035 · GP mailbox transport

An original segmented transport carries a complete 32-bit mailbox read/write
over the 31-bit payload of the toggle/acknowledgment HPS GP protocol. It uses
two segments for normal reads and writes, caches the upper read half, and
enforces one bus request per logical operation.

This experiment connects the transport to the real pooled console's
transactional mailbox in simulation. Two Rust UDP hosts retain their
existing driver and communicate through simulated GP segments; this is not
yet an ARM/Linux hardware driver.

```sh
bash test.sh
```

The unit test covers variable bus latency, stable backpressure, malformed
segments, state errors, retries, aborted writes and reset during a partial
write. The integrated test verifies that the unchanged Rust netplay
protocol converges with actual RTL mailbox buses, and each logical read or
write produces exactly one bus transfer. See [RESULTS.md](RESULTS.md).

No hardware access, programming or physical CDC signoff is performed.
