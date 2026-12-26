# Experiment 009 · Hybrid State

**Question:** Can incremental RAM rollback coexist with small complete checkpoints for the rest of a core's deterministic machine state?

![Hybrid state rollback architecture](architecture.svg)

A CPU's registers, clock counters and random-state generators cannot be inferred from RAM alone. This experiment combines the [Page Undo](../008-page-undo) memory controller with a separate ring of small register checkpoints and input records. One rollback coordinator executes both operations and publishes a frame only after the whole corrected timeline completes.

## Reproduce

```sh
cd experiments/009-hybrid-state
bash test.sh
```

[Results and methodology →](RESULTS.md)

## Design

The experimental core's register checkpoint contains a 32-bit frame counter, accumulator, PRNG state and flags (128 bits total). Its 16 KiB RAM lives behind the page-undo controller. Each tick updates registers and submits two acknowledged memory writes. Repeated writes within a page require only one before-image for that frame.

The coordinator implements this transaction:

1. At frame start, save the complete register checkpoint and inputs, then open the RAM undo frame.
2. Issue a step to the attached core. Route every core write through the incremental RAM history, acknowledging each mutation only after the before-image and write are complete.
3. Validate the core's returned frame number; close the RAM frame and verify the memory frame number also advanced.
4. On a late input, rewind RAM to the requested frame, restore the exact accompanying register checkpoint, and replay with the corrected input history. Old register checkpoints are regenerated during the replay.
5. Publish only the final registers after the corrected timeline reaches the requested present. Faults quarantine the scheduler rather than publish a partially restored frame.

The controller's register width and history depth are parameterized; the attached core must provide complete frame-indexed checkpoints and a ready/valid step/restore interface. A step response must only be issued after that step's final memory write has completed, and the core may not write during a restore. This study tests the 128-bit/four-frame configuration.

### Scope

The example core intentionally uses synthetic register transformations and writes, not a commercial CPU or game. It exercises the contract in simulation. Real integration must cover *every* RAM writer (including DMA and peripheral writes), memory reads and bus arbitration, all other mutable device state, and output buffering. Fault quarantine freezes the published registers, but does not magically undo partial private RAM modifications caused by a later-state fault; recovery must use a verified checkpoint or coordinated reset/reinitialization. No physical test or clock-speed claim is made.
