# 038 · Rust GP netplay

Both independently paced Rust netplay hosts now own their GP segment encoding
and acknowledgment state through the 037 driver. The test runs the existing
019 network schedule and exact CPU/output oracle against two live RTL
console processes that expose only raw GP words and read-only diagnostics.

The build step reuses the earlier harness at its adapter import boundary
rather than maintaining a second copy. It checks that the expected import
is present exactly once. The protocol and scheduler are unchanged.

```sh
bash test.sh
```

The two GP codecs recover uncertain raw port observations/receipts while the
existing mailbox sequence driver independently recovers uncertain bus-level
receipts. UDP loss, duplication, delay and rollback are exercised concurrently.
No real HPS port, board hardware or physical CDC is exercised.

See [RESULTS.md](RESULTS.md).
