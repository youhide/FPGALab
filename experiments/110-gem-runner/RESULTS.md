# Study 110 results

![Actual confirmed image after moving left with one gem collected](moved.png)

Linux, Icarus Verilog 12.0 and Python 3.

| Check | Observed |
|---|---:|
| Original ROM size | 32,768 bytes |
| Initialization slices | 5 |
| Executed gameplay fields including speculative work | 5 |
| Total virtual master ticks including replay | 1,738,542 |
| WAI idle master ticks | 1,713,560 |
| Confirmed canonical renderer read requests | 6,960 |
| Actual complete rendered images | 3 |
| RGB555 pixels independently compared | 49,152 |
| Simulated fabric cycles | 1,899,062 |

The original game begins with the player at (2,2),
gem at (4,3) and score zero. The regression runs Right
to (3,2), speculatively runs Down to (3,3), and refuses
a render of the unconfirmed source. It rewinds to the
prior boundary and compares the entire restored
655-bit device/raster checkpoint. Corrected input Right
then Down moves the controlled player to (4,3), collects
the gem and respawns it at (12,12) with score one.
After confirmation the visible score indicator and both
objects are captured. A final Left moves to (3,3);
the score and respawned gem remain.

All 16,384 pixels in each of the three captured images
are compared against an independent arithmetic extraction
from the original ROM's bitplanes and palette with the
expected game coordinates. The confirmed renderer
per image reads 16 palette words, 256 map entries and
2,048 planar tile rows, totaling 2,320 requests.
No speculative image reaches the front bank.

| Captured image | Confirmed slice | Actual modeled field / H / V |
|---|---:|---|
| Initial | 5 | 0 / 335 / 8 |
| Collected | 8 | 2 / 219 / 227 |
| Moved | 9 | 3 / 222 / 226 |

Scripted play through the same interactive frontend with
`--moves RRD` also passed: three executed gameplay fields,
1,025,238 virtual master ticks, 1,004,724 WAI idle ticks,
9,280 read requests and four complete pixel-verified
images. The final game state was player (4,3), gem
(12,12), score one. This is a genuine controller-driven
game program, not a static rendered demonstration.

![Field-based game test and capture scope](evidence.svg)

Image hashes (all original actual RTL pixel captures):

- `initial.png`: SHA-256 `5a2539abf6c9701f590679dcfec273a0afe503f0da5223adf05985d5227b02a5`
- `collected.png`: SHA-256 `ac099650c0455806c8959228f5065f34ec4b262ffd0a27e477af8ee429ab59e8`
- `moved.png`: SHA-256 `797c3502311ebedc80f5e4a7ad7c2d9cb8715597442ff19883df2658da16a06b`

The nominal field geometry follows the already measured
Study 106 model; the field scheduler now advances WAI
time and performs a VBlank-driven program update.
CPU external and DMA virtual time are retained, but
missing instruction-internal cycles, true interrupt
offsets, refresh, raster deadlines and full PPU
behavior remain explicit limitations. Rendering holds
a confirmed source lease and is a snapshot operation,
not a concurrent real-time raster scan. The larger
model has not been synthesized or fitted. No external
copyrighted software, physical hardware or programming
image was used. The official first-board qualification
gate in [Study 109 handoff](../109-snes-autonomous-diagnostic/HANDOFF.md)
remains separate.
