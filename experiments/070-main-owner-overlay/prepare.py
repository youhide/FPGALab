#!/usr/bin/env python3
"""Create a pinned, local-only source overlay; never edit the upstream tree."""
import argparse
import hashlib
from pathlib import Path
import re
import shutil

HERE = Path(__file__).resolve().parent
LAB = HERE.parents[1]
PIN = "0d894524ef78f4253a69269f9c1c3711840bd929"
HASHES = {
    "main.cpp": "baca43e16082f7bd0038330ca5490ec5de6e3c9e5f4abaccdb9e2daa2cc8aecb",
    "scheduler.cpp": "1ecb8206d526f01a9606f79976ef0d0f7eb6e54ed5337ddb59cb41d19c7485be",
    "fpga_io.cpp": "35ba9cc6fc20889b6b2a8547258d32c366c00c55e3d402664b619167645eccb2",
    "user_io.cpp": "2eb26810fad59cd657f8f5a878436b2b7a9613a780d699daa4845d411b602905",
    "Makefile": "af7352b455b8240311f94bf22bacd5d181ea17c3a5984972fe168629d5eb6b8c",
    "spi.h": "a76120eceb3a2c0df2ec0d09509f3bc41c9de4eaa0301a4d22cef77557fd9a46",
    "fpga_io.h": "19a57c25fe4aab594b475c5b2c40003cfb1f020df29ce5ea5287e5b79a5b7916",
}
COMPONENTS = (
    "062-owner-ipc/cpp/owner.hpp",
    "063-bounded-owner-word/cpp/bounded_word.hpp",
    "063-bounded-owner-word/cpp/bounded_word.cpp",
    "066-v3-private-owner/cpp/owner_v3.cpp",
    "068-portable-guest-launcher/cpp/supervisor.hpp",
    "068-portable-guest-launcher/cpp/supervisor.cpp",
    "068-portable-guest-launcher/c/launcher.c",
    "069-arm-platform-owner/cpp/platform.hpp",
    "069-arm-platform-owner/cpp/platform.cpp",
)


def replace_once(path, old, new):
    data = path.read_bytes()
    old, new = old.encode(), new.encode()
    if data.count(old) != 1:
        raise ValueError(f"{path.name}: expected one exact anchor")
    path.write_bytes(data.replace(old, new, 1))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("source", type=Path)
    p.add_argument("output", type=Path)
    args = p.parse_args()
    source, dest = args.source.resolve(), args.output.resolve()
    if (dest.exists() or dest == LAB or LAB in dest.parents
            or dest == source or source in dest.parents or dest in source.parents):
        p.error("output must be a new directory outside both source trees")
    for name, digest in HASHES.items():
        if hashlib.sha256((source / name).read_bytes()).hexdigest() != digest:
            p.error(f"pinned source mismatch: {name}")
    shutil.copytree(source, dest, ignore=shutil.ignore_patterns(".git", "bin"))
    target = dest / "fpgalab"
    target.mkdir()
    for component in COMPONENTS:
        contents = (LAB / "experiments" / component).read_text()
        contents = re.sub(r'#include "\.\./\.\./[^"]+/([^"/]+)"',
                          r'#include "\1"', contents)
        (target / Path(component).name).write_text(contents)
    for name in ("runtime.hpp", "runtime.cpp"):
        shutil.copy2(HERE / name, target / name)

    for name in ("main.cpp", "scheduler.cpp", "fpga_io.cpp", "user_io.cpp"):
        path = dest / name
        # Preserve the original copyright header and every existing include.
        data = path.read_bytes()
        first = data.index(b"#include")
        path.write_bytes(data[:first] + b'#include "fpgalab/runtime.hpp"\n' + data[first:])
    for name in ("main.cpp", "scheduler.cpp"):
        replace_once(dest / name, "user_io_poll();",
                     "user_io_poll();\n\t\tfpgalab_owner_poll();")
    replace_once(dest / "fpga_io.cpp", "const char *xml)\n{\n\tOsdDisable();",
                 "const char *xml)\n{\n\tfpgalab_owner_invalidate();\n\tOsdDisable();")
    replace_once(dest / "fpga_io.cpp", "void fpga_core_reset(int reset)\n{",
                 "void fpga_core_reset(int reset)\n{\n\tif (reset) fpgalab_owner_invalidate();")
    replace_once(dest / "user_io.cpp", "\tcur_status[s] = (char)x;",
                 "\tif (start == 0 && (x & 1)) fpgalab_owner_invalidate();\n\tcur_status[s] = (char)x;")
    replace_once(dest / "user_io.cpp", "\t\tspi_uio_cmd16(UIO_BUT_SW, map);",
                 "\t\tif (map & BUTTON2) fpgalab_owner_invalidate();\n\t\tspi_uio_cmd16(UIO_BUT_SW, map);")
    with (dest / "fpga_io.cpp").open("a") as out:
        out.write("""
#ifdef FPGALAB_OWNER_ENABLED
uint32_t fpgalab_owner_gpo() { return fpga_gpo_read(); }
uint32_t fpgalab_owner_gpi() { return uint32_t(fpga_gpi_read()); }
void fpgalab_owner_write(uint32_t value) { fpga_gpo_write(value); }
#endif
""")
    makefile = dest / "Makefile"
    replace_once(makefile, 'MAKEFLAGS += "-j $(shell nproc)"', 'MAKEFLAGS += -j 2')
    replace_once(makefile, "BUILDDIR = bin", "BUILDDIR = bin$(if $(filter 1,$(FPGALAB_OWNER)),-owner,)")
    replace_once(makefile, "IMG =     $(wildcard *.png)",
                 "ifeq ($(FPGALAB_OWNER),1)\nCPP_SRC += $(wildcard ./fpgalab/*.cpp)\nendif\nIMG =     $(wildcard *.png)")
    replace_once(makefile, "rm -rf bin", "rm -rf $(BUILDDIR)")
    replace_once(makefile, "CFLAGS\t= $(DFLAGS)",
                 "ifeq ($(FPGALAB_OWNER),1)\n\tDFLAGS += -DFPGALAB_OWNER_ENABLED\nendif\nCFLAGS\t= $(DFLAGS)")
    with makefile.open("a") as out:
        out.write("\n.PHONY: fpgalab-launcher\nfpgalab-launcher:\n\t@mkdir -p $(BUILDDIR)\n\t$(CC) -std=gnu99 -Wall -Wextra -Werror -O2 fpgalab/launcher.c -o $(BUILDDIR)/fpgalab-launcher\n")
    print(f"Prepared pinned Main_MiSTer {PIN}; activation is not wired.")


if __name__ == "__main__":
    main()
