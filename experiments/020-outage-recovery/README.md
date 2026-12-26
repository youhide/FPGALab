# Experiment 020 · Outage Recovery

**Question:** Can the independently paced Rust/RTL netplay stack stop speculating during a complete in-flight network outage, resume when communication returns, and terminate safely if it does not?

![Network outage and recovery flow](architecture.svg)

This study reuses the live two-peer harness from [019](../019-rust-netplay) and changes the relay fault scenario. The blackout is triggered by observing an actual controller datagram for frame 8 or later, not by the host frame scheduler. Pending relay deliveries are purged, and every subsequent packet in both directions is discarded during the blackout.

Two scenarios share the same endpoint policy:

- **Recovery:** restore transport after a 1,500 ms blackout. Both peers must stall inside their bounded rollback and unacknowledged-input windows, then finish all 24 frames with the exact reference outputs.
- **Abort:** never restore transport. An endpoint with no valid session datagram for three seconds explicitly aborts its session, stops sending commands and reports its final frontiers. Already captured confirmed output is checked; unfinished speculative frames are not called successful.

An endpoint with full history does not evict unconfirmed input to keep running. Timing uses the Linux monotonic clock; it is not a physical frame or latency measurement.

## Run on Linux

```sh
cd experiments/020-outage-recovery
bash test.sh
```

Optionally set `CAPTURE_DIR` to an existing output directory to save both native confirmed rasters. The study also records exact local capture traces and the relay outage interval. See [RESULTS.md](RESULTS.md).

The permanent-outage test establishes safe termination of the simulated session, not reconnect/resynchronization, rejoining with a transferred checkpoint, or a physical hardware failover.
