# 060 · Version 2 fit probe

An offline fit probe connects a diagnostic bundled-word stimulus to
the raw Cyclone V HPS GP primitive, version-2 extension, GP mailbox,
pooled console, scaled presenter and paced PCM. This is **not** the
official complete MiSTer wrapper or a replacement for its HPS owner.
The raw diagnostic stimulus is solely for open-flow resource/timing
investigation; do not deploy its image.

Run `bash test.sh` for the behavioral HPS model and exact output
comparison. With the pinned source-built Yosys and nextpnr-mistral
tools from 027, run `bash route.sh /path/outside/lab/new-output 3`.
The output directory must not exist, and the generated files stay
outside this source repository. No board access or programming occurs.

[Study results](RESULTS.md)
