# Study 101 results

![Measured direct CPU I/O and integrated interrupt replay](evidence.svg)

Linux Icarus Verilog 12.0, both default entry-point tests passed.

| Check | Observed |
|---|---:|
| Accepted direct CPU I/O transactions | 73 |
| Explicit controller data bits compared, including restored tail | 50 |
| Timer modes checked | H, V, H+V |
| Original CPU instruction/boundary steps | 40 |
| Accepted NMI edges | 2 |
| Accepted IRQ entries | 2 |
| Physical WRAM writes including interrupt stack | 20 |
| Full RAM image comparison after replay | 131,072 bytes |
| Coordinated invalid restore cases | 2 |

The original program sets interrupt/control and manual joypad
registers, enables CPU IRQ delivery, waits, executes an NMI
handler then a timer IRQ handler, and stops. After both
interrupts, actual handler outputs at WRAM $20–$23 are
`C2 41 C2 5C`: NMI status, pad 1 first bit, timer status,
pad 2 first bit. These are full byte comparisons including
the global MDR bits inherited from the actual operand fetches.

Restoring at the first WAI boundary then replaying the same
scheduler events produces the same complete CPU state
`05320000801d000001ff00000000005c`, device state
`1b60000db02817fe000218041`, and all WRAM bytes.
Both CPU and peripheral checkpoint rejection paths preserve
the final state. This is not an RTL memory journal: the test
owns and restores the external RAM image and holds the
scheduler at the matching timeline boundary.

The event model tests disabled and late-enabled VBlank NMI,
flag clear without losing a queued edge, a fresh next VBlank,
ack, H/V/HV comparison boundaries and timer IRQ disable.
The controller test latches both standard pads, checks bit
order and saturated ones, restores mid-shift, changes live
pad inputs, and confirms the original latched tail replays
exactly. Auto-read enable, write to a read-only register and
read from a write-only timer register are refused.

## Reference and scope

- Nintendo, *SNES Development Manual*, Book 1:
  [manual index](https://snes.nesdev.org/wiki/SNES_Development_Manual).
- Anomie, *SNES Register Explanation*, contains hardware
  observations of controller sequence, register driven
  bits and timer/NMI flags:
  [original reference](https://github.com/gilligan/snesdev/blob/master/docs/snes_registers.txt).
- Anomie, *SNES Timing Doc*, describes measured interrupt
  and register delays not yet modeled here:
  [hardware timing observations](https://github.com/naffnuff/SnesEmulator/blob/master/doc/Anomie%27s%20SNES%20Timing%20Doc).
- [SNESdev CPU MMIO](https://snes.nesdev.org/wiki/MMIO_registers)
  and [controller reading](https://snes.nesdev.org/wiki/Controller_reading).

No source or test program is copied from a game or emulator.
Digital event comparison at supplied coordinates is not
dot/master-clock-accurate SNES timing. Auto-read, real
peripheral clocks, bus cycles, all remaining CPU I/O,
DMA/HDMA, PPU/APU and full cartridge decoding remain separate.
No synthesis, device fitting, programming or hardware
qualification is claimed. Study 099 board-facing evaluation
remains unchanged and vendor fitting is outstanding.
