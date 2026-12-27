# 080 · Vendor build handoff

![Source preparation and remaining hardware qualification gates](evidence.svg)

The 065 v3 MiSTer core-facing candidate receives a repeatable full
vendor-flow entry point. It prepares a **new, local-only** directory
from the pinned original template and lab components, enables
multi-corner timing analysis (disabled in the template by default),
bounds compilation workers, and hashes every prepared input.

Prepare without Quartus:

```sh
python3 build.py /path/to/pinned/Template_MiSTer /path/to/new/local-build
```

Only after installing the **official** Quartus Prime Lite/Standard
17.0.2 Build 602 and Cyclone V device support, use a new output directory:

```sh
python3 build.py /path/to/pinned/Template_MiSTer /path/to/new/local-build \
  --quartus-sh /path/to/quartus/bin/quartus_sh
```

The compiler path and version are explicit; the runner invokes the
documented [complete Quartus command-line flow](https://docs.altera.com/r/docs/683325/18.1/quartus-prime-standard-edition-user-guide-scripting/compilation-with-quartus_sh-flow)
only. It captures the return code, log and local hashes for the flow,
fitter, timing, pin and programming-file artifacts. Even a successful
compile is merely a candidate for manual review. The runner never
invokes a programmer, transfers artifacts, enables the host owner or
sets a hardware-qualified flag.

```sh
bash test.sh
MISTER_TEMPLATE_DIR=/path/to/pinned/Template_MiSTer bash test.sh
```

The 079 standalone diagnostic is a separate original CPU experiment;
this handoff does not claim that its partial 65C816 CPU is integrated
into the older v3 board-facing console.

[Study results](RESULTS.md).
