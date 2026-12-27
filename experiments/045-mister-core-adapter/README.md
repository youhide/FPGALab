# 045 · MiSTer core-facing console adapter

The original pooled console, registered scanout, GP transport and PCM
pacer now connect to the public emu port header and core-specific EXT_BUS
of the official pinned MiSTer template. The adapter does not take over the
system's raw HPS GP primitive; ordinary HPS/file transactions are not
claimed by the local extension protocol.

```sh
bash test.sh
# With the clean pinned template already extracted:
MISTER_TEMPLATE_DIR=/path/to/pinned/template bash test.sh
python3 prepare.py /path/to/pinned/template /tmp/fpgalab-mister-console
```

The default test uses the externally documented port fixture and a
behavioral HPS stand-in. Supplying the exact upstream template additionally
prepares a separate build project, verifies original and upstream hashes,
checks command prefixes and port names, and executes the actual pinned
hps_io RTL in both default and optional interface configurations.

Preparation does not compile Quartus, generate a deployable image or
program hardware. The official framework and its licensing notices remain
in the separately prepared local directory. See [RESULTS.md](RESULTS.md).
