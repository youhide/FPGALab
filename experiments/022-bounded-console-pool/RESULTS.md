# Study 022 · Bounded Console Pool

An explicitly bounded guest write contract allows the original one-store-per-frame CPU to use a four-page shared history pool without altering the tested rollback, mailbox or confirmed output behavior.

![Four-page pool with confirmed-floor retirement](architecture.svg)

## Memory footprint and mapping

| Configuration | Fixed-bank console | Bounded pooled console |
|---|---:|---:|
| Live word RAM | 16 KiB | 16 KiB |
| Reserved undo history | 64 KiB | 512 bytes |
| Total word RAM | 80 KiB | 16.5 KiB |
| Raster double buffer | 37.5 KiB | 37.5 KiB |
| Maximum unconfirmed frames | 4 | 4 |
| History guarantee | Full 16 KiB per frame | At most one 128-byte before-image per frame |

For this specific immutable program and four-frame window, reserved undo memory is reduced by 99.2%. It is not a guarantee for a general console whose workload can modify many pages per frame.

| Mapped primitive | Shared-clock fixed console (016) | Bounded pooled console |
|---|---:|---:|
| ALUT2–6 | 2,562 | 2,595 |
| Arithmetic ALUT | 1,328 | 1,453 |
| FF | 2,113 | 2,283 |
| M10K | 120 | 57 |
| MLAB | 614 | 333 |

The full mailbox console also maps to 57 M10K cells versus 120 in study 017. Both new configurations passed Yosys 0.52 Cyclone V mapping and structural checks. The 52.5% reduction in mapped M10K primitives reflects the narrower workload contract and smaller allocated history. General mapped LUT and arithmetic overhead remain visible rather than being hidden by the memory reduction. See raw [console](console-stat.json) and [mailbox console](mailbox-stat.json) statistics.

![Mapped block-memory reduction](resources.svg)

## Exact functional verification

The guard test rejected a second write before it reached the pool, and refused an impossible confirmation frontier. No new frame was published. The integrated standalone oracle checked two register checkpoints, 8,192 RAM words, 96,000 raster pixels and 1,664 PCM samples. The peak was four pages; confirmed history was retired before new work.

The live Rust network test then operated two pooled mailboxes at independent rates:

| Observed metric | Peer A | Peer B | Total |
|---|---:|---:|---:|
| Logical frames | 24 | 24 | 48 |
| Late corrections | 18 | 17 | 35 |
| Replayed frames | 36 | 32 | 68 |
| Mailbox transport retries | 235 | 229 | 464 |
| Peak allocated before-image pages | 4 | 4 | — |
| Confirmed-floor retirements | 13 or 14 | 14 or 13 | 27 |
| Final released floor | 23 | 23 | — |

The relay intentionally dropped 221 UDP datagrams. Both local histories remained at or below four allocated pages; output matched at all 12 reference checkpoints, 49,152 exact RAM words, 230,400 pixels, and 7,168 PCM samples. The diagnostic messages from the two simulator processes can be interleaved, hence the retirement counts are reported as a pair rather than attaching process order to a player ID.

![Actual raster from the pooled RTL through the Rust netplay path](confirmed.png)

The run's [measurement log](measured-run.txt) contains counters from both peers. The [complete regression](regression-run.txt) also passed with exact-output totals unchanged and 192 dropped datagrams. It does not contain system paths or credentials.

## Scope and tradeoffs

This architecture relies on an enforced one-write-per-frame contract for the original fixed ROM. One write can introduce at most one new dirty page; repeated corrections first rewind and reclaim the affected entries. Other cores may require reservation based on a safe worst-case budget, an abort/retry protocol, or overflow storage. Here unexpected exhaustion or a contract violation faults closed; an in-progress frame may have partial private RAM mutations, so the output is not published and recovery requires reset/reinitialization. The interface does not claim recoverable replay after a bound violation.

The tests and family mapping run entirely on Linux. They do not prove a fitted Cyclone V design, actual board clock rate, hardware CDC/reset behavior, physical video/audio output, or compatibility with an existing console.
