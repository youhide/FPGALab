# 043 · MiSTer core extension framing — results

![Core-specific extension framing and GP handoff](evidence.svg)

The pinned official [hps_io interface](https://github.com/MiSTer-devel/Template_MiSTer/blob/d6324f239f43d3b357ddcd82326e10533e32af6e/sys/hps_io.sv#L203-L223)
exposes the inbound 16-bit word, strobe, ordinary/file enables and a
core-specific extension response/claim field. This study implements
original protocol words on that interface:

| Prefix | Subsequent words | Response |
|---|---|---|
| F6A0 | one dummy | 464C signature, 0001 revision |
| F6A1 | GP request low, high | 0000 accepted, E001 busy/conflicting request |
| F6A2 | two dummies | atomic snapshot of GP response low, high |

Ordinary commands pass through unclaimed, even if their later data word
equals an extension prefix. File traffic is not claimed. A partial write
is discarded when the frame ends. A complete valid write establishes the
payload and toggles request on the next edge. Identical retransmissions do
not toggle a second time. Changed payload at the same request phase is
rejected.

The Linux simulation connects the extension bridge to the original 032
echo and checks 256 distinct acknowledged GP publications, then retries
all 256 identical words with no additional publications. Changed payload,
incomplete frames, ordinary-word collisions and file traffic are verified.

These prefixes are local experiment identifiers, not a registered MiSTer
command allocation. Future framework revisions require a collision check.
The host must serialize exclusive extension sessions with ordinary MiSTer
I/O. This is not an implementation of the system firmware's HPS transport;
no physical HPS registers or device are accessed.
