# 114 · Results: automatic joypad read

![Modeled controller read interval and actual result bytes](evidence.svg)

| Verification | Result |
|---|---:|
| Nominal sampling duration | 4,224 master ticks |
| Mid-read rollback point | 1,000 ticks |
| Actual original ROM controller result independently compared | 16 bytes, exact |
| Integrated physical memory word checks | 98,572 |
| Integrated modeled virtual ticks | 1,384,152 |
| Device checkpoint | 931 bits |

The controller captures the two 12-button states in SNES serial order,
appends the four unconnected low bits, preserves the previous result during
a read, and emits the settled words. The first direct test uses arbitrary
pad bit patterns and deliberately changes them during the read; the
captured result survives the change. It confirms the exact nominal
countdown, disabled start, busy status, refused manual/early access,
fabric-clock stalls and restore/replay of a partly completed read.

The original 32 KiB LoROM boots, enables autojoy and NMI, sleeps with WAI,
then polls $4212 for the busy interval in its NMI handler. It writes all
eight settled bytes and a field counter into WRAM. Two input sets are
executed by the actual instruction decoder and timebase, not a testbench
register injection. A wrong second field is rewound and corrected, then
the corrected CPU, complete device checkpoint and all 49,280 physical
memory words are compared after a second rewind/replay. The field command
has an explicit maximum of 1,024 retired instructions, still subject to
the same journal reserve and rollback-window checks.

An independent Snes9x 1.63 libretro build (official [source revision
921f9f7](https://github.com/snes9xgit/snes9x/tree/921f9f7b83660eb44ad263022a57a4a029057c37))
ran the same original LoROM bytes. The reference frontend used physically
plausible nonconflicting D-pad directions, because the emulator can filter
opposing directions. The actual final WRAM bytes were:

| Sample | Actual RTL and independent reference |
|---|---|
| Field 1 | `c0 a5 10 71 00 00 00 00` |
| Corrected field 2 | `00 80 50 09 00 00 00 00` |

The comparison script requires a separately obtained Snes9x core and
compares captured output files byte-for-byte. No code from the reference
emulator is included in the RTL or the ROM.

## Scope

[Anomie's measured timing notes](https://github.com/gilligan/snesdev/blob/master/docs/timing.txt)
describe a first-VBlank-line automatic read lasting 4,224 master cycles,
with a start observed between dots 32.5 and 95.5. We use one fixed nominal
point (dot 74); the actual phase relationship across fields, physical
serial latch pulses, partial intermediate words, overscan, multitap and
other controller types are outside this model. We deliberately reject
result reads, manual controller access and NMITIMEN writes during the
modeled sampling interval instead of inventing an overlap behavior.
Snes9x confirms **settled register values**, not physical event timing.
The original SNES has a more complex master clock/CPU, PPU, DMA, and
controller timing relationship than this experiment. No full-platform
compatibility, hardware programming, vendor fitter or electrical claim is
made.
