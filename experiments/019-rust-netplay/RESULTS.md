# Study 019 · Rust Netplay

Two Rust hosts independently operated the actual transactional mailbox of two live RTL consoles while controller datagrams traveled through an impaired UDP loopback relay. At the same time, both Rust drivers faced skipped mailbox requests and accepted commands with missing receipts. Neither network packets nor mailbox retries transmitted a game checkpoint.

![End-to-end independent netplay](architecture.svg)

## Captured run

Each peer ran 24 logical frames with different nominal host step periods (3 ms and 17 ms). The relay applied an initial one-way blackout, approximately 20% subsequent loss, artificial delays of 3–34 ms, and selected duplicates. The transport fault model deliberately omitted or withheld the first doorbell receipt of every command.

| Observed metric | Peer A | Peer B | Total |
|---|---:|---:|---:|
| Unique received controller inputs | 24 | 24 | 48 |
| Speculative advances | 16 | 19 | 35 |
| Late RTL corrections | 12 | 16 | 28 |
| Replayed logical frames | 19 | 33 | 52 |
| Local stall ticks | 517 | 74 | 591 |
| Peak speculative frames | 4 | 4 | — |
| Peak unacknowledged inputs | 4 | 4 | — |
| Completed mailbox command sequences | 66 | 70 | 136 |
| Mailbox transport retries | 202 | 247 | 449 |
| Doorbell receipts withheld after acceptance | 44 | 47 | 91 |
| First doorbell omitted before delivery | 22 | 23 | 45 |
| Actual mailbox bus reads | 5,253 | 6,914 | 12,167 |
| Actual mailbox bus writes | 333 | 355 | 688 |

The relay received 1,353 ingress datagrams, deliberately dropped 288, scheduled 173 duplicates, forwarded 1,236 and had two pending at shutdown. These counts are from one [observed wall-clock run](measured-run.txt); scheduling can change them between repetitions. The [complete regression run](regression-run.txt) independently converged through 213 dropped datagrams and 474 mailbox retries, with identical exact-output totals.

![Local checkpoint completion traces from the observed run](trace.svg)

## Exact verification

The independent Rust instruction interpreter ran the two authoritative input streams after the live simulation ended. It did not drive either peer during the session.

| Evidence | Exact matches |
|---|---:|
| Register checkpoints | 12 |
| 32-bit RAM words | 49,152 |
| Display pixels | 230,400 |
| Tagged PCM samples | 7,168 |

![Actual confirmed raster captured through the Rust and UDP path](confirmed.png)

The frame is emitted by the RTL's display path at the final local checkpoint, enlarged from 160×120 using nearest-neighbor scaling. Bus transactions were accepted through the actual mailbox, not hierarchical force operations. Full-state RAM inspection is a test-only diagnostic. The separate model verified output after both peers finished.

## What remains

The relay is a Linux localhost impairment harness and both hardware cores are Icarus Verilog processes; real Internet links, independently clocked physical FPGAs, board-specific ARM–FPGA transports, congestion control, cryptographic session authentication, clock drift, reconnection/resynchronization, sequence rollover, physical video/audio output and commercial console compatibility remain unverified. The local capture checkpoints occur every four confirmed logical frames, rather than continuously rendered real-time play. Wall-clock traces include emulator execution, diagnostics and host scheduling and must not be interpreted as physical netplay latency.
