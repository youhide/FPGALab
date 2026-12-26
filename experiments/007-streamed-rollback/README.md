# Experiment 007 · Streamed Rollback

**Question:** Can a rollback engine rewind and replay a core with 16 KiB of actual persistent state while exchanging checkpoints through a narrow stream, instead of using a full-state parallel bus?

![Streamed rollback integration architecture](architecture.svg)

This experiment combines the transaction-oriented rollback approach from [study 005](../005-transactional-core) with the copy-on-write word store from [study 006](../006-streamed-checkpoints). A new simulation test core contains a mutable 16 KiB word array. An independent test oracle recalculates its complete state from the corrected input history.

## Reproduce

```sh
cd experiments/007-streamed-rollback
bash test.sh
```

[Study, measurements and limitations →](RESULTS.md)

## Architecture

- Before each step, the controller exports the current frame's full state to the checkpoint store using a 32-bit word stream. Only after the save and core-export operation both complete may the controller execute the frame.
- For a correction, the controller validates the requested frame against the retained input history. The requested snapshot streams into the core's inactive staging bank.
- Only after the complete read and core-import acknowledgment succeed (and both frame tags match) does it issue the explicit import commit. On replay, it exports corrected checkpoints for each frame, rather than retaining checkpoints from a now obsolete timeline.
- A publication pulse and frame number are emitted only after the target current frame has been reached. A reported fault freezes the published frame and prevents new commands until shared reset; during an incomplete import, the active core bank remains unchanged.

The simulation core's two state banks support staged restore. The checkpoint store itself keeps four logical snapshots in five physical banks, with one shared staging bank for atomic replacement. Both interface stages use a 32-bit word stream and acknowledged transactions; actual storage sits outside the scheduler.

### Fault containment contract

The controller aborts the checkpoint store on fault and prevents further steps until reset. The attached core and storage must share that reset or implement an equivalent controlled cancellation protocol. The controller currently exposes only a publication event and frame counter, not a complete rendered frame. If a fault occurs **after** a successful import during later replay, the private core state may be historical; external output must be isolated using the publication contract. The partial import/export fault cases tested here preserve the previous active state. A continuous display/audio buffer is future work.

### Next research target

The current memory model accepts one word transaction at a time; a deep replay therefore costs many simulated edges. Before targeting a full console, evaluate burst transactions, memory bandwidth and page/dirty-state tracking. Independently verify that a real core captures all frame-critical state, that display/audio remain stable, and that core and memory timing domains are safe. No physical FPGA, synthesis result, game ROM or MiSTer bitstream is claimed.
