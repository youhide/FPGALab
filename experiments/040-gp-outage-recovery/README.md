# 040 · GP netplay outage recovery

The earlier 020 network-outage harness is reapplied to the complete 038 raw
GP path, including Rust segment codecs at both peers and actual RTL mailbox
transports. We verify both temporary recovery and deliberate termination
during permanent loss.

```sh
bash test.sh
```

With the optional ARMv7/QEMU prerequisites in 039:

```sh
bash test-arm.sh
```

The original netplay scheduler, speculation limit, and exact CPU, RAM,
video and PCM oracle are reused. The raw GP transport has its own injected
uncertain receipts below the original mailbox-level retry layer. The
optional ARM run executes the same host machine code under Cortex-A9
emulation. No physical HPS hardware is used.

See [RESULTS.md](RESULTS.md).
