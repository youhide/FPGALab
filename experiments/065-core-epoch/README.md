# 065 · Core-local reset epoch

Version 3 adds explicit arming against a reset-generation counter
retained across soft core resets. The extension refuses ordinary
read/write transactions until a fresh host has queried the current
generation and armed it. A reset unknown to the owner therefore
revokes the old guest's write authority without adding generation
words to every steady-state GP operation.

Run `bash test.sh` for direct RTL and Rust codec/serializer cases.
Set the exact pinned MiSTer template for actual hps_io simulation:

```sh
MISTER_TEMPLATE_DIR=/path/to/pinned/template bash test.sh
python3 prepare.py /path/to/pinned/template /tmp/fpgalab-v3-core-epoch
```

The v3 source candidate intentionally rejects the v2 host. It includes
the reduced PCM ratio and is not a deployable board image.
[Study results](RESULTS.md).
