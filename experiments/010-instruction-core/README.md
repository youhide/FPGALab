# Experiment 010 · Instruction Core

**Question:** Can the hybrid rollback architecture restore a machine that actually fetches, decodes and executes instructions, including RAM loads and intercepted stores?

![Instruction core and bus architecture](architecture.svg)

The previous experiment used direct synthetic state transformations. This experiment defines a small, original instruction set and a clocked CPU implementation, along with an independent Rust interpreter. The CPU executes a fixed program between explicit frame boundaries, reading and writing a 16 KiB address space. A response-aware memory arbiter shares the transaction port between CPU loads and the [incremental memory history](../008-page-undo); all stores still go through the [hybrid rollback coordinator](../009-hybrid-state).

## Reproduce

```sh
cd experiments/010-instruction-core
bash test.sh
```

[Full study and measurements →](RESULTS.md)

## Experimental ISA

Instructions are 16-bit words. Registers R0–R3 and arithmetic are 32-bit, memory is 32-bit word-addressed (4,096 words), and low 12 address bits select a RAM location. Each instruction has a four-bit opcode, two-bit destination, two-bit source, and eight-bit unsigned immediate.

| Opcode (hex) | Operation |
|---|---|
| 1 | LOAD Rd, [Rs + imm] |
| 2 | STORE Rd, [Rs + imm] |
| 3 | ADD Rd, Rs |
| 4 | ADDI Rd, imm |
| 5 | XOR Rd, Rs |
| 6 | INPUT Rd |
| 7 | JNZ Rd, imm (absolute instruction address) |
| 8 | JMP imm |
| 9 | YIELD (complete a frame) |

All destination-register writes set a zero flag. The timer counts instructions rather than physical clocks, so memory stalls do not change the logical state. A malformed instruction or unsuccessful memory transaction traps; a bounded execution budget prevents the test program from running forever without a yield.

The 18-word program is original, not a cartridge ROM from an existing console:

```text
start:  INPUT r2
        LOAD  r3, [r0]
        ADD   r3, r2
        ADD   r3, r1
        STORE r3, [r0]
        ADDI  r0, 1
        ADDI  r1, 3
        YIELD
        LOAD  r3, [r0]
        XOR   r3, r1
        STORE r3, [r0]
        ADDI  r0, 1
        ADDI  r1, 1
        INPUT r2
        JNZ   r2, skip
        ADDI  r1, 7
skip:   YIELD
        JMP   start
```

The canonical 256-bit frame-boundary checkpoint uses eight 32-bit words in this order from least to most significant: frame, PC, R0, R1, R2, R3, timer, flags. In-flight transactions are not checkpointed: frame boundaries occur only after loads/stores complete. Restore reinstates those architecturally visible registers, while page undo restores the RAM.

The arbiter locks one memory master from request until its response is accepted, preserving the response's ownership across backpressure. It arbitrates simultaneous requests by alternating preference after acceptance. Only the CPU load path can bypass the write interceptor; every store passes through incremental history.

## Scope

This is a deliberately small original CPU, not a 6502, 65C816, MIPS or a commercial console. The test program is immutable; there are no interrupts, graphics, audio, mapper timing, external ROM compatibility or deployed bitstreams. The result is a tested architectural foundation for studying more complete instruction cores, not evidence of cycle accuracy against existing hardware.
