# Experiment 027 · Open Cyclone V Flow

**Question:** Can an original circuit and the autonomous rollback test be synthesized, placed, routed and serialized for the exact DE10-Nano Cyclone V without the vendor compiler?

![Open flow evidence](evidence.svg)

This is a deliberately limited offline evaluation of the experimental Cyclone V backend in [nextpnr](https://github.com/YosysHQ/nextpnr) and the [Mistral bitstream library](https://github.com/Ravenslofty/mistral/tree/nextpnr-latest). It uses original logic plus pin locations from the pinned [MiSTer template sys.tcl](https://github.com/MiSTer-devel/Template_MiSTer/blob/d6324f239f43d3b357ddcd82326e10533e32af6e/sys/sys.tcl), not a modified or complete MiSTer framework.

## Run the functional simulation

```sh
bash test.sh
```

The counter and the self-test LED wrapper are checked in Icarus Verilog. The wrapper uses the unmodified Study 023 rollback controller, Rally core and immutable oracle ROM. Two reset-separated executions must yield the exact passing state and counters from Study 023.

## Optional open place-and-route

Use Yosys 0.52 and a compatible source-built nextpnr. The route script is intentionally separate from ordinary regression: it requires the experimental backend and generates raw RBFs and detailed logs only in a new external output directory. Do not load these RBFs on physical hardware.

### Pinned compiler sources

On a Linux host with CMake 3.25+, Ninja or Make, GCC/C++17, Boost (program options, iostreams, thread and dependencies), Eigen3, liblzma development files, and Python 3 installed:

```sh
mkdir open-tools && cd open-tools
curl -fL https://codeload.github.com/YosysHQ/nextpnr/tar.gz/refs/tags/nextpnr-0.11.1 -o nextpnr.tar.gz
curl -fL https://codeload.github.com/Ravenslofty/mistral/tar.gz/6a97d3e7e89d9830018904f184d4780b7bdae204 -o mistral.tar.gz
printf '%s\n' \
  '2af682d94abf3f3e116f2fad36dc7db314fa93bfbb185e63619f2ec4f5fe40dc  nextpnr.tar.gz' \
  'eb1954ae44d200e77b05f63c33aab7216b4c8f055e9bc422559a6b6a85fb54fe  mistral.tar.gz' | sha256sum -c -
tar xzf nextpnr.tar.gz
tar xzf mistral.tar.gz
cmake -S nextpnr-nextpnr-0.11.1 -B build -G Ninja \
  -DARCH=mistral -DMISTRAL_ROOT="$PWD/mistral-6a97d3e7e89d9830018904f184d4780b7bdae204" \
  -DBUILD_PYTHON=OFF -DBUILD_GUI=OFF -DUSE_IPO=OFF -DCMAKE_BUILD_TYPE=MinSizeRel
cmake --build build --target nextpnr-mistral -j 1
```

The release tag resolves to `62e659ed6748e9f60b2a4aa25dd4fe79a9605881`; its README specifically recommends Mistral's nextpnr-latest branch, pinned above. The serial build is intentional: concurrent generation of the routing databases exceeded the test host's memory. Tool dependencies were Debian 13 packages extracted into a separate local prefix; the versions were CMake 3.31.6, Ninja 1.12.1, GCC 14.2.0, Boost 1.83 and liblzma 5.8.1. The built upstream tools remain external to this repository.

From the experiment directory, with the compiler and its libraries on the relevant paths:

```sh
NEXTPNR_MISTRAL=/absolute/path/to/open-tools/build/nextpnr-mistral \
  YOSYS=/absolute/path/to/yosys bash route.sh /tmp/fpgalab-open-route
```

Read [RESULTS.md](RESULTS.md) for the observed timing, utilization, RBF sizes and limitations. The RBF output is an **offline toolchain probe** only, not a MiSTer-compatible core, not an electrical signoff, and not a verified bitstream for loading onto a board.
