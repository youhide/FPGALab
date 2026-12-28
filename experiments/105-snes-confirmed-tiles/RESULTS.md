# Study 105 results

![Actual confirmed 32×32 pixel image](confirmed-image.png)

Linux, Icarus Verilog 12.0; default test and optional
PNG capture passed.

| Check | Observed |
|---|---:|
| Actual CPU boundary steps | 192 |
| Confirmed source slice | 3 |
| Accepted read-only canonical owner requests | 6,260 |
| Complete image publications | 2 |
| Complete image pixels | 1,024 |
| Exact displayed RGB555 comparisons | 3,072 |
| Speculative source requests rejected | 1 |
| Interrupted staging renders rejected | 1 |

The original reset-vector program writes two different
8×8 2bpp tile patterns, sixteen tilemap entries with
horizontal and vertical flips, and four CGRAM colors.
It enables display and stops. Three bounded CPU slices
include 192 boundary steps (including held STP steps).
The renderer rejects an inspection after the first
unconfirmed slice, without publishing any front image.

After the current slice is explicitly confirmed, a stable
source lease allows the renderer to issue three read-only
memory requests for each pixel: tilemap entry, tile row
and palette word. A complete staging image swaps to the
front bank; all 1,024 samples match an independent
arithmetic tile/palette oracle. A second render loses
source authorization while reading; the previous front image
is retained, and all pixels are compared again. A third
attempt completes and swaps atomically. All 1,024 pixels
match once more, totaling 3,072 exact comparisons.

![Confirmed presentation and staging boundary](evidence.svg)

The capture PNG is produced by converting actual RGB555
samples to RGB888 and nearest-neighbor integer scaling.
SHA-256:

`1d6aedd21f66b1777374b5f7d39060c8ca5a10a41b32a12c28a94c57f7e311d5`

This is a constrained diagnostic tilemap sampler built
on the documented layout in [Study 102](../102-snes-ppu-ports/RESULTS.md).
It uses the [canonical memory owner](../103-snes-memory-owner/RESULTS.md)
and [bounded instruction slices](../104-snes-slice-scheduler/RESULTS.md).
It exposes only a complete image while source memories
are confirmed and held stable. The integration lease is
a test-controlled single-owner boundary, not a production
concurrent scanout/DMA arbitration contract.

Tilemap base, tile base and blank state are fixed/latching
diagnostic inputs. There is no actual PPU frame time,
pixel-clock raster, historical-frame rendering while
speculation proceeds, priority/scroll/sprite composition,
audio timebase, or device fitting. The image is real
simulation output, not a game screenshot or hardware
qualification.
