# 066 · Version 3 private owner — results

![Core and owner generations in the private IPC path](evidence.svg)

## Integration

The v3 core-local authorization is now present throughout the
supervised C++ owner and Rust private guest. The earlier v2 study
remains unchanged. The v3 IPC whitelist adds only the four-word
generation query and arm operations. It retains fixed-size envelopes,
request IDs, owner generation, bounded completion and a single
owner-selected bus. Rust never maps hardware, and the owner starts
only the explicitly chosen guest over the inherited private endpoint.

The two reset identities have different jobs:

- The core-local v3 generation revokes authority after a soft reset,
  including one the owner has not observed.
- The owner generation prevents a new guest from adopting an existing
  or uncertain platform lifecycle. It changes only when explicitly
  established by the owner.

## Verification

The C++ owner fixture opens the first guest and forces a real simulated
core reset immediately after v3 arming, without advancing the owner's
generation. The guest's next GP connection attempt fails because the
core's read authorization is revoked. It exits cleanly without
submitting a stale command. The supervisor refuses a new guest in the
same owner generation. After explicit owner generation advancement,
a newly started guest queries core generation 2, arms it and executes
an exact sequence-zero STEP. Neither guest independently accesses
the platform bus.

| hps_io model | Rejected old guest | Fresh guest STEP | Selected sessions released | Word transfers |
|---|---:|---:|---:|---:|
| Behavioral fixture | 1 | 1 | 100 | 396 |
| Exact pinned upstream RTL | 1 | 1 | 100 | 396 |

Each run reports 19 bus reads and four writes from the legitimate
fresh operation; no old unauthorized operation reaches the mailbox.
The prepared v3 source combines the reduced PCM ratio with the core
epoch extension. The C++ supervisor retains its private inherited
socketpair and explicit generation-only restart rules.

## Limits

The actual platform callback uses an RTL subprocess in this fixture.
The deadline-aware 063 hardware callback still needs real platform
owner integration. This is a host and RTL proof, not a full
Main_MiSTer patch, physical reset detector, reconfiguration-persistent
counter, complete framework fit or board test. The earlier v2 network
results do not establish v3 end-to-end packet-fault behavior.
No device has been accessed.
