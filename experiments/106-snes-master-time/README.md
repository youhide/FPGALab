# 106 — SNES master-clock geometry and external bus pacing

This separates the **modeled master time** of the CPU and
PPU from the number of fabric clocks an external memory
backend consumes. The actual original CPU issues timed
byte transactions, with 6/8/12 master ticks by CPU-address
region and the accepted MEMSEL ($420D bit 0) state.
An explicit NTSC noninterlaced raster counter advances on
those virtual master ticks.

![Measured external bus time and nominal NTSC geometry](evidence.svg)

The timebase implements 340 dots per line, normally
1,364 master ticks due to two six-tick long dots
(323 and 327), and the short 1,360-tick odd-field line
240. Each field has 262 lines. Normal and overscan
VBlank boundaries and HBlank dot boundaries are exposed.
The 53-bit checkpoint contains the complete modeled
field number, H/V positions and subdot. Restore rejects
noncanonical positions.

The pacer snapshots each CPU byte request and counts its
region's master ticks before exposing it to the backend.
If the backend is late, virtual time is deliberately
frozen, not allowed to silently depend on backend fabric
latency. MEMSEL is handled as an explicit timed write.
The fast-ROM setting is retained and restorable at
an idle CPU request boundary.

This remains a **virtual external transaction model**.
The existing instruction-level CPU omits internal
cycles, dummy accesses, physical interrupt polling and
WRAM refresh pauses. The pace wrapper does not charge
missing cycles or claim physical real-time throughput.
A real clock scheduler must account for them, DMA and
peripheral access deadlines before cycle-level SNES
compatibility is possible.

```sh
bash test.sh
```

The first test checks measured address-table page edges
and compares every tick of a normal and short NTSC field.
The second instantiates the original CPU and real I/O and
WRAM models, switches MEMSEL in an original program,
and compares timing and state across deliberately
different backend-delay schedules.

[Results and references](RESULTS.md).
