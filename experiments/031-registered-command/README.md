# 031 · Registered command boundary

The 030 multi-stage CPU moves the next observed routing bottleneck away from
instruction execution. This experiment registers the autonomous command ROM
outputs before asserting a host/confirmation request, separating command
decode from the console's ready and restore control paths.

The original 029 autonomous console and 030 CPU are unchanged. The new
sequencer inserts a PREPARE stage; the command fields remain stable until
the corresponding operation completes. It preserves the same expected
register snapshots, rollback semantics and confirmed output.

```sh
bash test.sh
bash route.sh /tmp/console-registered-command-1 1
bash route.sh /tmp/console-registered-command-2 2
bash route.sh /tmp/console-registered-command-3 3
```

The Linux test reuses the 029 oracle, two reset-separated scans and fault
injection. The optional offline routing probe uses the 027 pinned toolchain.
No physical device is programmed. See [RESULTS.md](RESULTS.md).
