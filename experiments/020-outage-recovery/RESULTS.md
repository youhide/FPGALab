# Study 020 · Outage Recovery

The Rust-to-RTL netplay path survived a complete, in-flight two-way blackout. The same endpoint policy aborted a permanent outage instead of overflowing its retained input/history windows.

![Outage recovery and bounded termination](architecture.svg)

## Observed recoverable outage

A controller datagram for frame 8 triggered a 1,500 ms blackout from 1,863 to 3,363 ms in the recorded Linux run. The relay purged six previously queued packets and dropped 1,393 ingress datagrams during the blackout.

| Metric | Peer A | Peer B |
|---|---:|---:|
| Local stall ticks during blackout | 402 | 76 |
| New steps starting after first second of blackout | 0 | 0 |
| Final head / confirmed / acknowledged | 24 / 24 / 24 | 24 / 24 / 24 |
| Peak speculative frames | 4 | 4 |
| Peak unacknowledged inputs | 4 | 4 |
| Late corrections | 17 | 15 |
| Mailbox transport retries | 251 | 249 |

Both independent consoles resumed from their retained histories after real UDP delivery returned. Across both peers, all 12 register checkpoints, 49,152 RAM words, 230,400 pixels and 7,168 tagged PCM samples matched the independent interpreter.

![Measured checkpoint traces with blackout interval](trace.svg)

![Final confirmed frame after recovery](recovery.png)

## Observed permanent outage

The second run triggered a permanent two-way blackout after frame 8 traffic appeared. The endpoints stopped advancing after the four-frame bounds were reached, then aborted when their respective valid-session receive timers expired. Each timer expires three seconds after the most recent eligible packet, not necessarily three seconds after the relay begins its blackout; frames already received can drain before the endpoint stalls.

| Metric | Peer A | Peer B |
|---|---:|---:|
| Last head | 12 | 10 |
| Last confirmed frame frontier | 8 | 8 |
| Last peer-acknowledged input frontier | 8 | 6 |
| Peak speculative frames | 4 | 4 |
| Peak unacknowledged inputs | 4 | 4 |
| Abort wall-clock timestamp | 4,523 ms | 4,889 ms |
| Steps after abort | 0 | 0 |

The last two confirmed captures for each peer were independently checked: four exact register checkpoints, 16,384 RAM words, 76,800 pixels and 2,816 tagged PCM samples. No speculative tail is counted as a recovered or completed session. This test does not perform a reconnect after abort.

![Last confirmed raster during permanent outage](abort.png)

Full observed output is saved in [measured-run.txt](measured-run.txt). The [full regression run](regression-run.txt) also passed both scenarios, with the same exact-output totals. Wall-clock values and packet counts are observations from this run and can vary with host scheduling.

## Limits

Both endpoints use simulated console RTL and loopback sockets, not real devices or the Internet. The test verifies bounded local stalls and explicit termination, not a lobby, a session rejoin protocol, a checkpoint exchange or cryptographic identity. The transport harness discards queued relay packets at blackout onset; packets already delivered to an endpoint can still be consumed. The host is not hard real-time, and actual device render/clock pacing remains unverified.
