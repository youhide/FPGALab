# 046 · Rust MiSTer extension port

An original Rust codec adapts the 043 framed 16-bit MiSTer core extension
to the 037 GP port interface. The existing mailbox driver remains unchanged.
The narrow WordTransaction trait requires a complete, serialized I/O
transaction with session cleanup even on error.

```sh
bash test.sh
# Optional actual pinned hps_io:
MISTER_TEMPLATE_DIR=/path/to/pinned/template bash test.sh
```

The Linux harness accepts raw 16-bit transactions from Rust; the GP encoding,
extension framing and mailbox operations run end-to-end. The actual pinned
hps_io option exercises its real extension response logic. See
[RESULTS.md](RESULTS.md). No real HPS driver or hardware access is involved.
