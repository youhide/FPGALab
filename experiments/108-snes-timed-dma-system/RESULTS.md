# Study 108 results

![Measured timed CPU/DMA integration and safe admission](evidence.svg)

Linux Icarus Verilog 12.0. Both integrated scenarios in
the default test passed.

| Check | Observed |
|---|---:|
| Timed replay CPU steps | 140 |
| General DMA writes | 72 |
| CPU external virtual master ticks | 2,720 |
| DMA virtual master ticks | 648 |
| Repeated corrected/exact slice virtual ticks | 964 |
| Backend waiting fabric clocks, first / corrected slice | 766 / 1,491 |
| Timed scenario canonical word comparisons | 197,120 |
| Page-pressure scenario retired steps / peak allocated pages | 58 / 29 |
| Page-pressure canonical word comparisons | 49,280 |
| Total physical word comparisons | 246,400 |

The original program enables MEMSEL, configures two DMA
channels which move 16 bytes into VRAM and eight into
CGRAM, enables display, samples controller 1 and writes
the selected bit into WRAM. The first bounded slice
sets up descriptors; the next runs the actual transfers.
The controller waits for the DMA owner to drain before
publishing. Assertions prohibit simultaneous CPU/DMA
device-bus access, simultaneous master-tick production,
or modeled time advancement while a backend is waiting.

Rewind of the second slice returns all 49,280 canonical
words to their known baseline. A changed controller input
changes the expected WRAM byte but consumes exactly the
same 964 modeled ticks, even under a different backend
waiting schedule. Rewinding and replaying the original
input again matches every one of the 128 CPU and 655
device checkpoint bits (including DMA descriptors,
MEMSEL and NTSC time), every word of the memory image
and the virtual time count. Explicit confirmation
releases historical pages at the current slice.

The capacity pressure test uses real CPU stores to 29
distinct 128-byte pages. After 58 boundary steps the
64-page history pool no longer has the required 36-page
reservation for another CPU+potential DMA step. The
coordinator aborts the open slice, restores the CPU,
device and virtual time checkpoint, frees its page
history and leaves prior published state intact.
Every physical word is compared against its baseline.
The test asserts measured 29-page peak and 58 steps,
rather than inferring them from the source program.

## Qualification boundary

Study 106's external access-time model and Study 107's
bounded general DMA are now composed; neither gains
extra physical accuracy merely through composition.
The 36-page reservation is conservative for these
particular CPU write paths and at-most-32-byte DMA
implementation, not a formal bound for full 5A22,
HDMA or concurrent writers. The executed test is an
instruction slice, not a true video frame. No rendering
during a timed slice, scheduler-driven WAI progression,
cycle-level CPU behavior, audio processor, physical
clock generation, FPGA fitting or hardware validation
is implied. The official Study 099 board-facing
diagnostic remains a distinct first-hardware candidate.
