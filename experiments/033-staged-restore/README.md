# 033 · Staged restore validation

Study 031's final modeled critical path starts at a saved restore register
and ends at a rollback working-state enable. This variant separates three
operations: response capture into private working state, per-word validation,
and acceptance/replay.

The public checkpoint is unchanged until the existing memory transaction
commits. A malformed core response can update private working state but
cannot publish that state; the controller latches fault and rejects the
operation. As in earlier studies, a fault requires a coordinated reset.

The study keeps the original 009 controller, the 030 CPU and the 031
sequencer in separate directories. It substitutes only the new controller
and previously validated CPU in the integrated harness.

```sh
bash test.sh
bash route.sh /tmp/staged-restore-route 1
```

The tests include the independent 128-bit state/memory oracle, integrated
console, live UDP/RTL peers, and a dedicated 256-bit restore-fault harness
that corrupts each word in turn. The routing test is offline only, with the
same 027 toolchain. No physical hardware programmed. [Results](RESULTS.md).
