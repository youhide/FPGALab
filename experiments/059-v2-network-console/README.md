# 059 · Version 2 network console

The previously isolated host components now drive two independent
console simulations through the 057 version-2 extension, serialized
UIO, 058 lifecycle guard, actual pinned hps_io and 047 adaptive
mailbox polling. The 054 authenticated bootstrap and 055 progress
liveness run unchanged at the network boundary.

```sh
MISTER_TEMPLATE_DIR=/path/to/pinned/template bash test.sh normal
MISTER_TEMPLATE_DIR=/path/to/pinned/template bash test.sh recovery abort
UNPACED=1 MISTER_TEMPLATE_DIR=/path/to/pinned/template bash test.sh normal
FORCE_DIAGNOSTIC_OVERLAP=1 MISTER_TEMPLATE_DIR=/path/to/pinned/template bash test.sh recovery
```

Without the pinned template, the script uses the documented behavioral
interface fixture. The optional unpaced run reproduces the tight-polling
baseline. All simulations are deliberately offline; the raster diagnostic
reads only the complete source framebuffer after publication, and the
output fixture uses a longer watchdog because RTL diagnostic capture
can take many seconds of host wall-clock time. The forced-overlap regression deliberately pauses one peer’s host observation loop so wall-clock outage accounting is tested without treating a missing stall tick as a gameplay failure.

[Study results](RESULTS.md)
