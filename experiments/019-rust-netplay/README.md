# Experiment 019 · Rust Netplay

**Question:** Can two independently paced Rust netplay hosts drive separate synthesized-capable console models through the real transactional mailbox, while both the UDP link and mailbox transport experience failures?

![End-to-end input-only netplay architecture](architecture.svg)

This experiment combines the bounded input window of study 015 with the Rust mailbox driver of study 018. Each endpoint owns an independent Rust host thread, UDP socket, frame/input history, mailbox driver and live Icarus Verilog process. The relay drops, delays and duplicates datagrams but never advances a console. Local mailbox transactions additionally experience intentionally skipped requests and withheld receipts. Each peer advances, corrects, confirms and captures output through its own driver.

## Run on Linux

```sh
cd experiments/019-rust-netplay
bash test.sh
```

Three Rust unit tests exercise encoding, receipt gaps, conflicting duplicates, invalid acknowledgments and bounded outstanding inputs. The integration runs two independently paced RTL simulations for 24 logical frames each. An independent Rust instruction interpreter compares all local capture checkpoints after both endpoints finish. Set `CAPTURE_PATH` to export the final native raster (PPM).

## Protocol and flow control

The 18-byte input-only UDP datagram uses big-endian fields: magic `FC19`, 32-bit session, one-byte player ID, 32-bit cumulative input acknowledgment, 32-bit controller frame and one-byte input. The special frame `0xffffffff` represents an ACK-only message with zero value. Each endpoint retains a maximum of four unacknowledged local inputs and advances at most four frames beyond the confirmed frontier. Gaps prevent cumulative receipt acknowledgment from advancing, and local missing inputs cause a bounded stall. Conflicting retained duplicates are refused.

The host uses typed Rust commands to invoke actual RTL rollback through the mailbox. A lost mailbox response retries the same sequence rather than advancing a second time. Confirmed output is captured at the endpoint's local checkpoint, without waiting for the other endpoint's capture. A global stop flag is used only for test teardown; it is not in the frame-advance path.

Read [RESULTS.md](RESULTS.md) for the measured run, diagnostics and limitations. This is still Linux loopback and simulation, not a physical MiSTer or browser netplay release.
