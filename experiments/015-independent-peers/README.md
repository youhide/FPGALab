# Experiment 015 · Independent Peers

**Question:** Can independently paced, live console simulations continue through UDP loss and jitter without a central frame barrier, while bounding both speculative history and unacknowledged inputs?

![Independent peer architecture](architecture.svg)

Two worker threads each own an independent console simulator process, UDP socket, local controller stream, clock-driven host loop and bounded input history. The relay only introduces transport faults; it does not coordinate simulation steps or confirmations. Each endpoint independently confirms consecutive frames once its actual remote input is known, and captures output at its own local four-frame checkpoint. At completion an independent instruction interpreter compares the outputs offline.

## Run on Linux

```sh
cd experiments/015-independent-peers
bash test.sh
```

Set `RESULTS_JSON` to retain the observed counters and local wall-clock capture trace. Unlike the earlier controlled-round experiment, measured counters and timestamps can vary with scheduling.

## Cumulative acknowledgments

The 18-byte, big-endian datagram contains magic `FC15`, 32-bit session ID, one-byte sender, 32-bit cumulative input-receive acknowledgment, 32-bit input frame and one-byte value. The special frame `0xffffffff` denotes acknowledgment-only. The receiver's acknowledgment is the first remote frame not yet available locally, not a rendering or simulation confirmation signal.

- An endpoint retains and retransmits its own inputs until cumulatively acknowledged.
- Its execution head may advance at most four frames beyond either its confirmed execution frontier or its remotely acknowledged input frontier.
- Remote inputs can arrive before their local execution, within a bounded receive window. Reordered arrivals cannot advance an acknowledgment over a missing input.
- A differing prediction invokes rollback in the local RTL. Already confirmed output is not replayed. A missing input or full history window causes a local stall, not a global one.
- Audio confirmation proceeds as remote inputs become available. Confirmed raster captures occur at the local four-frame checkpoints; neither endpoint waits for the other's capture.
- Endpoints continue acknowledgment exchange until both have finished; the harness then tears down the session.

See [RESULTS.md](RESULTS.md) for the measured trace and limitations. No physical FPGA or external network service is required.
