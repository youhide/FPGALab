# Experiment 017 · Host Mailbox

**Question:** Can an external software host control the integrated rollback console through a small, synthesizable, retry-safe command interface, rather than directly toggling its internal signals?

![Transactional host mailbox](architecture.svg)

The mailbox exposes a 32-bit word-addressed, single-clock request/response interface. It holds bus responses under backpressure. Command parameters are staged, then atomically latched on a sequence-numbered doorbell. One active command is allowed. Retrying the active or most recently completed sequence cannot execute it twice. Observable state is captured in a coherent snapshot at command completion.

## Register map

Addresses below are word offsets (multiply by four for a byte-addressed adapter).

| Word | Access | Purpose |
|---:|---|---|
| 0 | R | Status: busy bit 0, boot-ready bit 1, completion-valid bit 2, hardware fault bit 3, completion code bits 15:8 |
| 1 | R | Next expected sequence |
| 2 | R | Last completed sequence; meaningful only when completion-valid is set |
| 3 | R/W | Staged command opcode |
| 4 | R/W | Staged controller argument |
| 5 | R/W | Staged target frame |
| 6 | W | Doorbell: submit expected sequence |
| 7 | R | Confirmed frame frontier at last completion |
| 8–15 | R | Latched 256-bit register snapshot, low word first |

Opcode 1 advances a frame using player 0 input in bits 1:0 and player 1 input in bits 3:2. Opcode 2 corrects the target frame in word 5, using input bits 1:0 and player select bit 2. Opcode 3 confirms the frame in word 5. Opcode 4 requests rendering of the confirmed state; completion means the renderer accepted the request, not that the frame was already displayed.

Completion codes: 0 success, 1 console rejection, 2 fault, 3 malformed/unsupported command, 4 rendering blocked because the current state is not confirmed. Invalid bus accesses, writes to staging during execution, commands before boot or wrong sequence receive bus-level rejection without consuming a sequence. A consumed command, successful or rejected by the console, advances the expected sequence modulo 2³². Reset restarts the sequence and invalidates completion; the external master must detect reset and discard stale outstanding transactions. This interface assumes a single bus master and requires a board-specific CDC/ordering adapter.

## Run on Linux

```sh
cd experiments/017-host-mailbox
bash test.sh
# Optional Cyclone V synthesis baseline (Yosys 0.52 + ABC):
bash synth.sh /tmp/fpgalab-mailbox-synthesis
```

The tests drive the actual console only through mailbox transactions. A second bench verifies sequence rollover, duplicate rejection and fault completion. See [RESULTS.md](RESULTS.md) for exact counts, captured raster and synthesis evidence. No physical transport or device is required.
