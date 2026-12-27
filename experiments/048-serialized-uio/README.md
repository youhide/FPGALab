# 048 · Serialized UIO session boundary

The Rust extension codec is isolated from the platform by a scoped 16-bit
word-bus interface. It admits only the three local extension frame shapes,
acquires one exclusive I/O session, sends the words, and always releases
the session after a successful acquisition. Uncertain transfer receipts
can be retried only after cleanup. Failed cleanup, reset, or ambiguous
ownership poison the session.

```sh
bash test.sh
MISTER_TEMPLATE_DIR=/path/to/pinned/template bash test.sh
```

The integration test uses the real paced mailbox path and raw begin/word/end
operations in the simulated 045 framework-facing console. The optional
actual upstream hps_io is exercised without touching real hardware.
See [RESULTS.md](RESULTS.md).
