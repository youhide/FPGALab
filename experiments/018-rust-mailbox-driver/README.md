# Experiment 018 · Rust Mailbox Driver

**Question:** Can a Rust host use the synthesizable mailbox to recover from missing transaction receipts without ever issuing duplicate frame advances, and still achieve exact integrated rollback output?

![Rust driver through a real RTL mailbox](architecture.svg)

The dependency-free Rust library defines a small `Bus` trait for word reads and writes. The driver stages a typed command, sends its numeric doorbell, waits for completion, and verifies the sequence and coherent snapshot. It retries an uncertain read, staging write or doorbell up to four attempts. A lost doorbell receipt always retries the same sequence; the mailbox suppresses duplicate execution. The caller receives the completion code rather than silently treating a rejected console command as successful.

An explicit reset, protocol mismatch, timeout or terminal transport error poisons the driver to prevent new commands after uncertainty. Connecting to an already-busy mailbox is refused. The transport is responsible for detecting reset and never replaying a request across reset epochs.

## Run on Linux

```sh
cd experiments/018-rust-mailbox-driver
bash test.sh
```

Four Rust unit tests verify uncertain-completion retry through sequence rollover, timeout poisoning, reset poisoning and non-adoption of an unknown active command. A live Icarus Verilog bridge translates line-oriented requests into the real mailbox bus. The test transport deliberately omits commands before delivery or withholds successful bus receipts to exercise the driver retry policy. The CPU interpreter is independent of the RTL, and diagnostic reads are used for verification only.

Set `CAPTURE_PATH` to export the final native 160×120 raster as PPM. See [RESULTS.md](RESULTS.md) for measured outcomes. This is not a Linux MMIO device driver, a physical ARM–FPGA transport or a production network stack.
