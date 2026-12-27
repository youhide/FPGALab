# 057 · Versioned transaction trailer

The previous extension used zero for normal write acknowledgments and
read prefixes. An unclaimed bus transaction returning zero could
therefore appear successful to the host. Version 2 adds explicit operation
markers, a mandatory final trailer and a completion marker. A partial
write is never published before its valid trailer. Version 1 and version 2
hosts/circuits intentionally cannot attach to one another.

Run `bash test.sh` for the Rust policy/codec tests, RTL fault checks and
host-to-simulated-console command path. To use the exact pinned upstream
hps_io implementation and prepare the separate v2 candidate:

```sh
MISTER_TEMPLATE_DIR=/path/to/pinned/template bash test.sh
python3 prepare.py /path/to/pinned/template /tmp/fpgalab-v2-candidate
```

The candidate is not a qualified board image. [Study results](RESULTS.md).
