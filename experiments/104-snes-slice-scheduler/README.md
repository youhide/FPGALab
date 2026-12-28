# 104 — Bounded instruction-slice scheduler

The actual original 65C816, controller/interrupt registers,
PPU memory ports and canonical three-region memory journal
are now driven by a single hardware coordinator instead
of test-side sequences of memory transactions and CPU steps.

![Automatic slice scheduling and input correction](evidence.svg)

The command interface supports:

- Advance a bounded slice of 1–64 CPU boundary steps with
  immutable controller and raster-event context. An optional
  dot event is emitted once before the first CPU step.
- Rewind to a retained slice boundary. The memory journal
  restores all modified regions; the coordinator restores
  CPU, device checkpoints and external input context.
- Confirm and release-before, retiring historical pages
  without modifying current CPU or device state.

The window is limited to four unconfirmed slices.
Eight tagged snapshot slots hold CPU/device/input boundary
state; modular frame-age and exact snapshot tags protect
against stale rewind. Publication changes only at a successful
advance or rewind. A separate memory inspection port is
used solely by the test when the coordinator is idle.

Before starting each CPU boundary step, four fresh page
slots must remain available. This is a conservative
admission budget for this CPU's current write paths
(native interrupt entry can push four bytes). If a
completed instruction leaves insufficient space for the
next, the coordinator aborts the entire open slice and
restores its preceding checkpoint, returning a normal
rejection rather than forcing the memory owner into
quarantine. Actual backend or unsupported CPU failures
remain sticky and fail closed.

This is intentionally an instruction-slice scheduler,
not the physical SNES frame, master-clock, raster or
audio timebase. A real scheduler must model those explicit
timings and ensure the memory budget remains valid with
DMA/HDMA and other writers.

```sh
bash test.sh
```

The integrated test uses real CPU instructions to sample
the manual controller latch, writes different WRAM bytes
from successive inputs, restores and replays three
changed slices, retires confirmed history, exercises
capacity-driven atomic abort, and retries a smaller safe
slice. [Results](RESULTS.md).
