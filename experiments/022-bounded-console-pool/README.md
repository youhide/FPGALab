# Experiment 022 · Bounded Console Pool

**Question:** Can the integrated CPU and its netplay/host path use a four-page history pool, provided that the core obeys an explicit per-frame write bound?

![Confirmed-floor adapter with bounded shared history](architecture.svg)

The immutable experimental CPU ROM from study 010 performs one store per logical frame. The adapter enforces at most one accepted write command per frame, and reserves four 128-byte before-image slots for the existing four-frame speculation window. It converts the old two-bit undo commands to the shared pool interface and retires only history below the confirmed-audio frontier before beginning or rewinding execution. The existing rollback controller, mailbox, renderer, audio gate and independent Rust netplay remain intact.

Under this workload contract, each speculative frame needs at most one history slot. Rewinding frees the corrected frames' slots before replay. A violated write bound, impossible confirmed floor, unexpected pool exhaustion or memory fault quarantines the controller, rather than presenting partially replayed state. More general variable-write cores will require a different admission/abort policy or larger history capacity.

## Run on Linux

```sh
cd experiments/022-bounded-console-pool
bash test.sh
# Optional Cyclone V-family technology mapping:
bash synth.sh /tmp/fpgalab-pooled-console-synthesis
```

The adapter guard test drives an extra write and invalid confirmation frontier into the real pool. The integrated test reruns the study 013 oracle. Then the unchanged Rust netplay runner from study 019 controls two live pooled console mailboxes and exercises both UDP impairments and uncertain MMIO responses. Set `CAPTURE_PATH` to export the last confirmed network raster as PPM.

See [RESULTS.md](RESULTS.md) for exact results and limits. This is a second console configuration; the fixed-bank reference remains available for comparison.
