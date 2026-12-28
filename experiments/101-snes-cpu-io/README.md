# 101 — CPU I/O interrupt and controller state

The original 65C816 now boots through the conservative Study 100
memory map and executes real interrupt handlers that read
CPU I/O and manual controller registers. The system has one
last-data register (MDR) across memory and CPU I/O, rather
than two independently visible open-data histories.

![CPU memory and I/O checkpoint composition](evidence.svg)

Implemented boundary-level subset:

- $4200: VBlank NMI enable and H/V timer interrupt mode.
  Automatic joypad reading is explicitly refused.
- $4207–$420A: nine-bit H/V compare targets.
- $4210: VBlank flag, read-clear and retained NMI edge delivery.
- $4211: timer flag read-clear and disabled-mode clear.
- $4212: external H/V blank state; no auto-read in progress.
- $4016/$4017: manual standard two-controller latch/serial
  read, B through R, four zeros then ones; write-only and
  read-only operations are distinguished.
- CPU-visible partial-data reads merge the documented driven
  bits with a single global MDR. The CPU version nibble is
  a configurable lab parameter (default 2).

The scheduler supplies H/V counts, dot events and blank levels.
The exact physical master-clock delays, simultaneous
event/enable races, NMI pin and CPU interrupt-sampling timing,
undriven electrical behavior and auto-read timing are not
implemented. The model specifies simultaneous event priority
explicitly; it does not claim that this priority is the
measured silicon rule.

The system coordinator prevalidates a CPU checkpoint and
reserved device bits before simultaneous CPU, peripheral and
MDR restore at an instruction boundary. External RAM and
scheduler inputs still belong to the system owner. The test
restores them consistently and verifies exact replay. The
97-bit device state is independent from the previous
128-bit CPU checkpoint.

## Reproduce

```sh
bash test.sh
```

The first test checks all three modeled timer modes, NMI
late enable and read-clear/ack behavior, serial controller
ordering and mid-shift restoration. The second uses the
actual Study 098 CPU and Study 100 bus, an original reset-vector
program, real interrupt vectors/RTI and a 128 KiB memory
backend under deterministic staggered backpressure.

[Measured results and references](RESULTS.md).
