#!/usr/bin/env python3
"""Prepare one opt-in platform-port exclusion gate around pinned legacy access."""
import argparse
from pathlib import Path
import shutil
import subprocess
import sys

HERE = Path(__file__).resolve().parent
BASE = HERE.parent / "071-quiescent-owner"

# All public scopes in fpga_io.cpp that touch cached GPO, raw fast
# writes, GPI, mapping/configuration, or the other core register window.
# The low-level helper fpga_gpo_write is used only inside these scopes
# (and the owner callbacks protected by the owner grant).
SUSPEND_SCOPES = (
    "int fpga_load_rbf(const char *name, const char *cfg, const char *xml)",
    "void reboot(int cold)",
    "void app_restart(const char *path, const char *xml, const char *exe)",
    "void fpga_wait_to_reset()",
)
SCOPES = (
    "static int socfpga_load(const void *rbf_data, size_t rbf_size)",
    "static void do_bridge(uint32_t enable)",
    "void fpga_core_write(uint32_t offset, uint32_t value)",
    "uint32_t fpga_core_read(uint32_t offset)",
    "int fpga_io_init()",
    "int fpga_core_id()",
    "int fpga_get_fio_size()",
    "int fpga_get_io_version()",
    "void fpga_set_led(uint32_t on)",
    "int fpga_get_buttons()",
    "int fpga_get_io_type()",
    "int fpga_get_hdmi_int()",
    "void fpga_core_reset(int reset)",
    "int is_fpga_ready(int quick)",
    "void fpga_spi_en(uint32_t mask, uint32_t en)",
    "uint16_t fpga_spi(uint16_t word)",
    "uint16_t fpga_spi_fast(uint16_t word)",
    "void fpga_spi_fast_block_write(const uint16_t *buf, uint32_t length)",
    "void fpga_spi_fast_block_read(uint16_t *buf, uint32_t length)",
    "void fpga_spi_fast_block_write_8(const uint8_t *buf, uint32_t length)",
    "void fpga_spi_fast_block_read_8(uint8_t *buf, uint32_t length)",
    "void fpga_spi_fast_block_write_be(const uint16_t *buf, uint32_t length)",
    "void fpga_spi_fast_block_read_be(uint16_t *buf, uint32_t length)",
)


def replace(path, old, new):
    data = path.read_text()
    if data.count(old) != 1:
        raise ValueError(f"unexpected source anchor: {path.name}: {old}")
    path.write_text(data.replace(old, new, 1))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("source", type=Path)
    p.add_argument("output", type=Path)
    a = p.parse_args()
    subprocess.run([sys.executable, str(BASE / "prepare.py"),
                    str(a.source), str(a.output)], check=True)
    dest = a.output.resolve()
    target = dest / "fpgalab"
    for name in ("bus_gate.hpp", "bus_gate.cpp"):
        shutil.copy2(HERE / name, target / name)
    source = dest / "fpga_io.cpp"
    replace(source, '#include "fpgalab/runtime.hpp"',
            '#include "fpgalab/runtime.hpp"\n#include "fpgalab/bus_gate.hpp"')
    for signature in SCOPES:
        replace(source, signature + "\n{",
                signature + "\n{\n\tFPGALAB_LEGACY_SCOPE();")
    for signature in SUSPEND_SCOPES:
        replace(source, signature + "\n{",
                signature + "\n{\n\tFPGALAB_SUSPEND_SCOPE();")
    replace(source, "\twritel(1, &reset_regs->ctrl);",
            "\t{ FPGALAB_LEGACY_SCOPE(); writel(1, &reset_regs->ctrl); }")
    # These two reset indications are sent using existing user I/O.
    # Cover the high-level lifecycle notification and subsequent command.
    user = dest / "user_io.cpp"
    replace(user, '#include "fpgalab/runtime.hpp"',
            '#include "fpgalab/runtime.hpp"\n#include "fpgalab/bus_gate.hpp"')
    replace(user, "void user_io_status_set(const char *opt, uint32_t value, int ex)\n{",
            "void user_io_status_set(const char *opt, uint32_t value, int ex)\n{\n\tFPGALAB_LEGACY_SCOPE();")
    # Acquire only for the actual reset-sensitive command, not arbitrary
    # button-related work that precedes the effective map.
    replace(user, "\t\tif (map & BUTTON2) fpgalab_owner_invalidate();\n\t\tspi_uio_cmd16(UIO_BUT_SW, map);",
            "\t\t{\n\t\t\tFPGALAB_LEGACY_SCOPE();\n\t\t\tif (map & BUTTON2) fpgalab_owner_invalidate();\n\t\t\tspi_uio_cmd16(UIO_BUT_SW, map);\n\t\t}")
    runtime = target / "runtime.cpp"
    replace(runtime, '#include "defer_gate.hpp"',
            '#include "defer_gate.hpp"\n#include "bus_gate.hpp"')
    replace(runtime, "const bool grant = idle();",
            "lab::BusGate::Owner lock(lab::platform_bus_gate());\n"
            "    const bool grant = lock.granted() && idle();")
    replace(runtime, "guest[0] != '/' || !on_owner_thread() || !idle()) return false;",
            "guest[0] != '/' || !on_owner_thread()) return false;\n"
            "    lab::BusGate::Owner lock(lab::platform_bus_gate());\n"
            "    if (!lock.granted() || !idle()) return false;")
    # Reap-only polling must not enter a potentially blocking legacy
    # readiness function when the owner try-lock failed.
    replace(target / "platform.cpp", "if(enabled_&&!hw_.ready(hw_.context))",
            "if(permit_io&&enabled_&&!hw_.ready(hw_.context))")
    print(f"Prepared {len(SCOPES)} port/mapping scopes and {len(SUSPEND_SCOPES)} suspended lifecycle scopes, plus two reset command scopes.")


if __name__ == "__main__":
    main()
