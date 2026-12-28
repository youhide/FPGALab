# 110 — Gem Runner: original field-driven console demo

**Gem Runner is a small original playable Linux RTL demo.**
The actual original 65C816 boots a 32 KiB LoROM-style
image, configures DMA, loads the authored 2bpp tile
graphics, palette and tilemap into the canonical memory
journal, enables VBlank NMI and waits in WAI. The original
program's interrupt handler scans a manual controller,
moves its player, collects a gem, increments its score
and updates the PPU tilemap. No emulator-side game code
produces these changes.

![Actual initial game image](initial.png)

![Actual collected-gem image: score indicator at top left, gem now bottom right](collected.png)

## Play on Linux

Requires Icarus Verilog 12 (iverilog/vvp), Python 3 and Bash.

```sh
# Interactive: U, D, L, R or . for one field per move; Q exits.
python3 play.py --output ./captures

# Reproducible input sequence: right, right, down collects the gem.
python3 play.py --moves RRD --output ./captures

# Complete rollback and graphics regression.
bash test.sh
```

The interactive frontend sends actual controller input
to the running RTL simulation, waits for a confirmed
field, and displays a terminal view and the resulting
128×128 RTL-rendered image saved as a nearest-neighbor
512×512 PNG. The Python model independently checks CPU
game-state results and all pixels; it does not render
the game in place of the actual RTL. It is turn-by-turn,
not real-time physical console play.

The original program and authored assets are generated
locally from [generate_game.py](generate_game.py).
Optionally export the original 32 KiB image with its
LoROM header and checksum:

```sh
python3 generate_game.py /tmp/gem-runner.hex /tmp/gem-runner.sfc
```

Neither the original ROM export nor this lab is
qualified on a commercial SNES, third-party emulator
or actual MiSTer. No third-party game ROM is required.

## System architecture

The field controller advances virtual master time
while the CPU is quiescent in WAI, stopping at the
next nominal NTSC VBlank so that the retained NMI edge
is captured before CPU execution resumes. It runs the
program's interrupt handler until WAI is reached again,
then commits the journal boundary. The first command
can advance an initialization instruction slice that
stops at WAI. CPU/DMA external timing, actual
memory/PPU writes and a 655-bit device/raster checkpoint
remain integrated. Rewind restores both the CPU
and virtual raster time.

The new confirmed renderer caches 32 palette colors,
reads each 16×16 tilemap entry and each 2bpp tile row
once, samples a standard 32-word tilemap stride, and
atomically swaps a complete 128×128 image. No speculative
partial image is published.

CPU internal cycles, precise 5A22 interrupt latency,
real PPU raster, full background/sprite composition,
audio, physical oscillator deadlines and general SNES
game compatibility remain unimplemented. This is a
real original demo on the modeled subset, not a
complete SNES emulator or FPGA release.

[Measured results](RESULTS.md).
