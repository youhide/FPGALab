# 050 · Offline qualification gate

An evidence-oriented release gate checks the public lab source tree and
measured routing decisions. An optional external-source audit validates
the exact upstream MiSTer template files and the pinned nextpnr/Mistral
backend files, then inventories the vendor-specific framework identifiers.

```sh
bash test.sh
python3 audit.py --template /path/to/pinned/Template_MiSTer --nextpnr /path/to/pinned/nextpnr
```

This is a read-only source audit. It does not modify either external project
or authorize hardware programming. See [RESULTS.md](RESULTS.md) for the
remaining full-framework and board qualification blockers.
