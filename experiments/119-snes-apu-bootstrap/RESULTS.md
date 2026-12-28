# 119 · Results: original SPC700 upload/execution and atomic ARAM

![Measured APU transfer and journal](evidence.svg)

| Verification | Measured result |
|---|---:|
| Standalone virtual master ticks / APU ticks | 10,000 / 476 |
| Clean-room initial ARAM byte clears | 240 |
| Actual original ROM boot slices | 49 |
| Uploaded original SPC700 program and second block | 300 + 4 bytes exact |
| Original SPC program's ARAM writes | 2 exact result bytes |
| CPU response independently compared | 5 exact bytes |
| Mid-upload replay interval | 1,388 master / 66 APU ticks exact |
| Integrated physical word checks | 263,299 |
| Integrated modeled master / APU ticks | 69,212 / 3,299 |
| Actual ARAM reads / writes including replay | 98 / 555 |
| Fabric holds with no conflicting virtual master tick | 15,964 |
| Physical live word count / device checkpoint | 65,824 / 1,803 bits |

The port contract uses distinct 65C816→SPC and SPC→65C816 latches,
including mirrored CPU addresses. The clean-room state machine waits
for the documented boot command, acknowledges uploaded bytes, retains
the wrapping 8-bit byte counter and advancing 16-bit destination,
supports a separate block and hands off to the uploaded entry address.
It clears the modeled page-zero RAM bytes through the same retained RAM
owner before announcing readiness. This is an independently written
functional protocol handler, **not** a reproduced or executed Nintendo
IPL ROM.

The original native-mode 65C816 program waits for AA/BB, uploads 300
bytes into ARAM at $0200 (the token wraps through FF→00), uploads four
bytes into $0600, then starts the original SPC700 machine code at $0200.
The actual instruction decoder loads and stores registers, branches,
reads CPU input ports and uses arithmetic to generate responses.
The second command reads the separately uploaded data block and
performs a different operation. The CPU writes captured responses to
WRAM and the SPC writes $10 and $5E to two real ARAM bytes.

Independently compiled [Snes9x 1.63 revision 921f9f7](https://github.com/snes9xgit/snes9x/tree/921f9f7b83660eb44ad263022a57a4a029057c37)
runs the **same original ROM**, through its own APU and protocol
implementation, and the five actual CPU response bytes match
byte-for-byte: `5a a5 10 99 5e`. All 304 uploaded bytes and both
SPC-written ARAM bytes are inspected from the RTL physical memory,
not a separate software state.

## Ownership and virtual clock

Physical live storage now contains 65,824 32-bit words: the previous
49,440-word WRAM/VRAM/CGRAM/OAM region, including its padding, followed
by 16,384 words of ARAM at word address $0C120. The same parameterized
before-image journal tracks writes for CPU, DMA, HDMA and SPC. This
avoids separate independently committed audio memory.

The nominal fractional accumulator adds 1,024,000 per virtual master
tick and emits one APU tick at threshold 21,477,272. The standalone
rate test proves 476 APU ticks after exactly 10,000 master ticks;
19 fabric-only stalls leave its checkpoint unchanged. Pending ARAM
transactions hold virtual time across the pacer, ordinary DMA and
HDMA and the APU engine keeps the memory request stable until ack.
The actual integrated test asserts no normal memory owner or virtual
master tick during an ARAM request. A checkpoint may retain a partly
executed SPC instruction, but cannot capture an outstanding memory
request. The 256-bit APU checkpoint includes the accumulator, phase,
registers, operands, both port vectors and upload address/counter.

The original ROM is rewound during the active upload and later again
at its terminal slice; both replayed CPU/device states and every word
of the 65,824-word physical image compare exactly. The mid-transfer
test also compares elapsed virtual master and APU ticks.

## Unified console integration regression

The actual [Study 118 HDMA original LoROM](../118-snes-hdma) also runs
through the new widened memory and APU-holding timed bus (without
launching an SPC user program). All 448 line snapshots, 40 real HDMA
writes and 131,654 full physical memory checks pass. Virtual raster
time stays at 1,022,120 ticks; all 57,344 RGB555 pixels and six HDMA
counter/table bytes match both the independent software oracle and
Snes9x. The final reference script runs both original ROM paths
end to end.

## Explicitly unsupported

SPC700 instructions are a deliberately bounded subset of immediate,
absolute and direct-page moves, A/X/Y register moves, simple arithmetic
and logic, flags, branches, absolute jump, NOP and STOP/SLEEP.
No arbitrary SPC driver compatibility is claimed. Unimplemented
opcodes fault. Unsupported upload into SPC MMIO, entry in the IPL
overlay region, invalid accumulator restore and unknown opcodes are
explicitly tested refusals. The clear/boot handler and protocol ack
timing are functional alternatives, not the original IPL instruction
timing or all initial power-on register values. The SPC instruction
microsteps are nominal, not a physical bus-cycle oracle.

Timers, S-DSP registers, actual DSP/BRR audio, exact SPC sleep/interrupt
behavior and analog/digital clock drift are future gates. No sound is
generated in this study. The ARAM owner is capacity-bounded; lack of
journal capacity faults rather than performing an untracked write.
No actual MiSTer programming, vendor fitter or board timing result
is included.

Reference documentation: [SNESdev Booting the SPC700](https://snes.nesdev.org/wiki/Booting_the_SPC700)
and [SPC700 driver transfer protocol](https://www.sneslab.net/wiki/SPC700/Driver_Upload).
The original payload and clean-room state machine are written locally
and contain no third-party firmware image.
