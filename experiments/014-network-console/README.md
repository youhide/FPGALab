# Experiment 014 · Network Console

**Question:** Can two live instances of the experimental CPU-based console exchange controller inputs, predict missing values, and converge through hardware rollback without exchanging the simulated machine state or presenting speculative output?

![Network console architecture](architecture.svg)

This experiment connects two independent Icarus Verilog processes running the integrated console from [013](../013-console-integration). Each owns one input stream. The host transports a 14-byte controller datagram over UDP loopback. The RTL handles replay, RAM recovery, audio confirmation and raster presentation; the Python interpreter is a separate verification oracle, not part of either simulated console.

## Run on Linux

```sh
cd experiments/014-network-console
bash test.sh
```

Two repeatable, seeded impairment schedules run automatically. Set `RESULTS_JSON` and `CAPTURE_PATH` to export the measured results and the final native 160×120 raster (PPM), respectively.

## Protocol

The network payload uses big-endian fields: four-byte magic `FC14`, 32-bit session ID, one-byte player ID, 32-bit frame number and one-byte input (two valid bits). Each local input is retained and sent redundantly until the four-frame barrier. The recipient checks the endpoint, packet layout, session, peer ID, input range and current speculation interval. A duplicate is idempotent, a contradictory duplicate is rejected, and old inputs cannot change confirmed output. This is a test protocol, not cryptographic authentication.

The harness postpones and drops datagrams deliberately, duplicates selected packets, and shuffles simultaneous deliveries. Actual delivered payloads cross local UDP sockets. The receiving peer commands its own RTL rollback adapter upon a mismatching prediction; the reference never supplies predictions or corrected state to either circuit. The two consoles can stall at the four-frame boundary until both have received their remote inputs. The test verifies exact full RAM, registers, complete rasters and confirmed PCM at each barrier.

See [RESULTS.md](RESULTS.md) for the evidence and scope. No FPGA board, ROM, external network service, credentials or commercial game is required.
