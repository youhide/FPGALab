# 107 — Bounded general DMA ownership

The actual original CPU now configures eight DMA channel
descriptors via $4300–$4376 and requests a transfer
through $420B. The controller retains all selected
channels and exclusively takes the device bus only after
the CPU reaches an idle instruction boundary. The CPU
cannot start another step until the transfer completes.

![DMA ownership, descriptor replay and measured counts](evidence.svg)

The implemented conservative A-to-B subset includes
all eight B-bus transfer patterns, ascending channel order,
fixed/increment/decrement source addressing, bank-local
16-bit address wrap in continuous WRAM banks, and retained
source address/count. A source ROM or WRAM byte is read
then written to one of the implemented PPU memory/control
ports. These writes use the same canonical physical memory
owner and journal as CPU writes.

Before acknowledging a trigger, the controller checks
the entire selected transfer's descriptor count and
address-window constraints. The default maximum is 32
bytes across all selected channels; at least that many
free history pages must be available for the worst case
of one new page per transferred byte. Count zero denotes
a 65,536-byte hardware transfer and is deliberately
refused in this bounded model. B-to-A, unsupported ports,
source-window crossing and non-open journal frame are
also refused. Actual backend failures quarantine the
transfer instead of reporting false completion.

The 456-bit checkpoint contains eight descriptors and
pending mask; restoration is restricted to a quiescent
boundary with no pending transfer. The system owner
must coordinate CPU, PPU, memory and DMA checkpoint
restoration. The integrated test does this and confirms
that the actual RTL journal restores all mutable memory.

The reported virtual cost is eight master ticks for
global start, eight per channel, and eight per byte.
It excludes measured DMA alignment, CPU-cycle resume,
refresh and interrupt delays. Physical DMA timing, HDMA,
reverse direction, automatic large-transfer admission
and concurrent renderer arbitration are not implemented.

```sh
bash test.sh
```

[Results and references](RESULTS.md).
