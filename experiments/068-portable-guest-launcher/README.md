# 068 · Portable trusted guest launcher

The 064 supervisor requires a recent GNU libc closefrom spawn
extension. This variant uses only standard POSIX spawn actions and a
small original trusted C99 launcher on Linux. Before any guest code
executes, the single-threaded launcher closes and verifies the inherited
descriptor inventory and checks that descriptor 3 is an already-connected
Unix stream. It then executes only the explicit absolute guest program
with a minimal environment.

Run `bash test.sh` for process lifecycle, descriptor isolation and
negative launcher cases. With the exact pinned MiSTer template:

```sh
MISTER_TEMPLATE_DIR=/path/to/pinned/template bash test-rtl.sh
```

This tests the v3 private guest over actual simulated hps_io. No
listener service, external repository modification or device access.
[Study results](RESULTS.md).
