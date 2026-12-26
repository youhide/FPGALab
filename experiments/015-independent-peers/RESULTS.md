# Study 015 · Independent Peers

Two separately paced host loops drove independent Icarus Verilog console instances over real UDP loopback. Both proceeded without a shared frame-step barrier, handled delayed or missing commands through local rollback, and finished with identical canonical machine state and confirmed output.

![Independent execution and acknowledgments](architecture.svg)

## Captured run

The relay deliberately imposed a 200 ms initial blackout in one direction and subsequently dropped roughly one in five ingress packets; retained packets received 3–34 ms artificial delays and selected duplicates. The nominal host step periods were 3 ms/17 ms; actual throughput was dominated by Linux simulation and output capture, not a physical console clock.

| Observed metric | Peer A | Peer B |
|---|---:|---:|
| Unique remote inputs | 32 | 32 |
| Speculative advances | 31 | 11 |
| Late corrections | 26 | 8 |
| Replayed logical frames | 63 | 16 |
| Local stall ticks | 287 | 34 |
| Peak speculative window | 4 | 4 |
| Peak unacknowledged inputs | 4 | 4 |
| Local capture checkpoints | 8 | 8 |
| First captured checkpoint (wall time) | 565 ms | 1,121 ms |
| Final captured checkpoint (wall time) | 5,985 ms | 5,496 ms |

The two simulations independently finished all 32 logical frames. One observed run processed 1,106 ingress datagrams, intentionally dropped 240, scheduled 115 extra duplicates, and forwarded 978. Other scheduled packets may remain in transit when both endpoints finish. Counts and timing are observations from the saved run, not fixed expected network timing.

![Measured local capture times, from the actual test trace](trace.svg)

## Exact output comparisons

After both simulations finished, the independent interpreter executed the two seeded input streams from the initial state. Its full register state, RAM and expected output were compared against all captured checkpoints in both peers.

| Evidence | Exact matches |
|---|---:|
| Register checkpoints | 16 |
| 32-bit RAM words | 65,536 |
| Display pixels | 307,200 |
| Tagged PCM samples | 12,032 |

A second run in the complete laboratory regression also passed (41 corrections, 83 replays, 275 dropped datagrams; identical exact-output totals). See [regression-run.json](regression-run.json). Both peaks remained within the four-frame bounds. Replaying a local prediction did not duplicate audio or publish a speculative image. The observed run is saved in [measured-run.json](measured-run.json); `RESULTS_JSON` can record a new run.

## Reproduction and limitations

Run `bash test.sh` from this experiment directory. Each peer processes only its own sockets and simulator commands. The relay has no access to registers or frame-control methods; the test oracle runs after the endpoints finish. The global completion flag terminates the test only; it never gates stepping or input confirmation.

The two host worker threads share a Linux process; their RTL is executed in separate simulator processes. Wall-clock values include OS scheduling, data collection and simulated raster production. They are not measured physical game latency, clock drift, synthesis timing, or Internet performance. The local capture boundaries currently allow full-state presentation every four confirmed frames rather than continuous real-time video. The protocol does not yet authenticate session or peer identity cryptographically, handle NAT, negotiate clocks, support sequence rollover, reconnect after a long outage, or transfer verified checkpoints. This is not a production network protocol or a full console core.
