# 118 · Results: direct/indirect HDMA and full-frame replay

![Actual RTL HDMA full frame, 2× nearest-neighbor](capture.png)

| Verification | Measured result |
|---|---:|
| Standalone channels / transfer patterns | 8 / 8 |
| Standalone native B-bus writes | 23 |
| Standalone table/data reads, including replay | 69 |
| Termination pointer checks | 8 |
| Original ROM boot slices | 57 |
| Original ROM line samples including replay | 448 |
| Original ROM HDMA B-bus writes including replay | 40 |
| Integrated physical memory word checks | 98,886 |
| Modeled virtual master ticks | 1,022,120 |
| Actual full raster independently compared | 57,344 exact pixels |
| Actual table/counter register bytes independently compared | 6 exact |
| Combined device checkpoint | 1,547 bits |

The eight-channel table walker is admitted only at a quiescent shared
bus boundary; standalone tests verify it waits seven fabric cycles for
the previous owner and preserves the pending backend read during a
17-cycle stall. All eight native transfer patterns and channel order are
checked; both direct and indirect channels terminate and replay with
identical table state. The actual original ROM uses mode 2 write-twice
scroll transfers on two channels, one direct and one indirect, and
enables HDMA only after the first NMI in VBlank. The integrated monitor
rejects simultaneous DMA/HDMA owners and simultaneous CPU/HDMA master
tick producers.

The first comparison exposed a real indirect termination discrepancy:
our pointer ended at C02A while Snes9x ended at C02B, despite identical
pixels. The walker now accounts for the indirect zero-descriptor
dummy fetch, with one extra byte on the last active channel and two
when a later channel remains active. The standalone eight-channel test
checks both forms, including the resulting pointer and mid-sequence
restore. The original ROM writes the six actual A2A/NTRL bytes to WRAM;
RTL and independent Snes9x now match exactly:
`10 c0 00 2b c0 00`.

The modeled field starts at the NTSC field boundary, and a nominal
HBlank event at dot 278 visits active channels in increasing order.
The original ROM supplies direct and indirect table data as follows:

| Visible lines | BG1 horizontal offset |
|---|---:|
| 0–3 | 259, 268, 276, 284 |
| 4–63 | 292 |
| 64–223 | 320 |

| Visible lines | BG2 vertical offset |
|---|---:|
| 0–1 | 257, 265 |
| 2–65 | 273 |
| 66–223 | 296 |

The actual 224 per-line scroll samples are inspected, rewound with the
entire CPU/device/memory state, and compared on replay. An independently
decoded original-ROM software oracle parses both HDMA tables and computes
the expected frame. A separately compiled official
[Snes9x 1.63 revision 921f9f7](https://github.com/snes9xgit/snes9x/tree/921f9f7b83660eb44ad263022a57a4a029057c37)
executes the same original LoROM and independently renders the entire
frame. All 57,344 normalized RGB555 samples and six observed CPU
register bytes match.

![Actual independent Snes9x full frame](reference-full.png)

## Model boundary

This is a retained transfer/scheduling and scroll-composition subset,
not a cycle-exact S-CPU or PPU. The 18-tick line, eight-tick channel
and eight-tick byte delays are nominal. The first descriptor is
loaded in the first modeled HBlank rather than the exact physical
field-init prefetch; subsequent descriptor reads are also deferred to
the next transfer opportunity. Initial overhead, physical CPU pause
phase, HDMA/S-CPU revision quirks, arbitrary DMA collisions and bus
errors are not timing-qualified. The integrated fixture uses WAI during
visible scanlines; the standalone owner-wait case exercises the
arbitration guard, not a complete simultaneous active-CPU timing corpus.

The supported B-bus destinations are only modeled BG scroll ports.
Reverse HDMA, arbitrary PPU/APU ports, live channel reconfiguration,
manual internal-counter writes and mid-visible-field enable are refused.
Normal DMA cannot reuse enabled HDMA channels in this conservative model.
The external test consumer stages the line register samples and
regenerates them on rollback; they are not an integrated real-time
scanline publication buffer. Physical raster arbitration, mode changes,
audio, cartridge enhancement chips, complete commercial game
compatibility and vendor fitter/board validation remain separate.

References:
- [Anomie's hardware timing observations](https://github.com/gilligan/snesdev/blob/master/docs/timing.txt), HDMA initialization and delays.
- [DMA/HDMA explanation and indirect terminator edge](https://wiki.superfamicom.org/dma-and-hdma).
- [Independent Snes9x reference implementation](https://github.com/snes9xgit/snes9x/blob/921f9f7b83660eb44ad263022a57a4a029057c37/dma.cpp), used only for independent test comparison.

No bitstream or physical programming is performed.
