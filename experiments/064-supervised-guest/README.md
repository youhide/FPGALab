# 064 · Supervised private guest

Instead of exposing a listening Unix socket, the existing bus owner
explicitly starts one known guest executable with a private inherited
connected socketpair. There is no listening path or independently
connecting process. The owner does not launch a new guest automatically,
or adopt a previous generation after disconnect. It closes the endpoint
on lifecycle change and reaps only its own child.

Run `bash test.sh` for the Linux process and descriptor checks. With
the exact pinned MiSTer template:

```sh
MISTER_TEMPLATE_DIR=/path/to/pinned/template bash test-rtl.sh
```

The latter spawns the original Rust guest, routes v2 IPC through the
C++ owner into actual hps_io RTL, and executes a real sequence-zero STEP.
No service, device mapping, network listener or external Main_MiSTer
change is created. [Study results](RESULTS.md).
