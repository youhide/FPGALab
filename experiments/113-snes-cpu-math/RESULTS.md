# Study 113 results

![Measured arithmetic coverage and reference results](evidence.svg)

Linux Icarus Verilog 12.0, official Snes9x 1.63
revision `921f9f7b83660eb44ad263022a57a4a029057c37`.

| Check | Observed |
|---|---:|
| Exhaustive unsigned 8×8 products | 65,536 |
| Unsigned 16÷8 directed dividend/divisor combinations | 32,768 |
| All divisor values covered | 256 |
| Nominal virtual ticks per multiplication / division | 48 / 96 |
| Actual original-CPU instruction slices per execution | 2 |
| Canonical physical memory word comparisons | 147,840 |
| Accumulated virtual ticks including replay | 3,876 |
| Actual RTL ↔ Snes9x register result bytes | 16 exact |

The direct test compares all 65,536 possible byte
products to independent arithmetic and compares 128
dividend values for each possible divisor. The divider
includes zero, maximum and generated mixed dividends.
It verifies busy state until the model's exact deadline,
refuses an early result read without changing state
while master time is stopped, restores a partial
multiplication checkpoint and obtains the same result.

The original integrated CPU program multiplies
255×255, repeats using retained multiplicand 255×1,
divides 65535÷255, then 0x9234÷0 and 0x9234÷7 using
the retained dividend. It waits long enough before
reading the result registers. Real CPU stores place
the observed bytes into canonical WRAM; the actual
memory journal rewinds all regions and the CPU/device
checkpoint, then the program executes again.
All 49,280 physical words are compared after first
execution, rewind and replay.

Both the actual RTL memory-owner observation and
Snes9x's observed system WRAM contain the same 16 bytes:

`01 FE FF 00 01 01 00 00 FF FF 34 92 E2 14 06 00`

The final values are compared directly by independent
capture, rather than assuming a passing internal
arithmetic oracle implies compatible MMIO.

## References and timing limitation

- Anomie, [SNES Register Explanation](https://github.com/gilligan/snesdev/blob/master/docs/snes_registers.txt)
  documents unsigned products, quotient/remainder,
  zero divisor behavior and nominal machine-cycle delays.
- Anomie, [SNES Timing Doc](https://github.com/gilligan/snesdev/blob/master/docs/timing.txt).
- [Snes9x official reference revision](https://github.com/snes9xgit/snes9x/tree/921f9f7b83660eb44ad263022a57a4a029057c37);
  its arithmetic register implementation explicitly
  notes that results are updated immediately rather than
  after the hardware delay. The cross-reference here
  validates **settled values**, not hardware arithmetic
  intermediate states or exact operation latency.

The RTL delay uses shared virtual master ticks and
six-tick arithmetic intervals, not physical CPU-cycle
counting including all internal/dummy/refresh/DMA cases.
Overlapping commands and early reads are explicitly
refused. Hardware synthesis, fitter, physical timing
and full 5A22 compatibility remain separate. No
third-party ROM, assets or emulator code are distributed.
