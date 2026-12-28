#!/usr/bin/env python3
"""Prepare the latest isolated 65C816 MiSTer diagnostic with pinned framework."""
import argparse,hashlib,json
from pathlib import Path

HERE=Path(__file__).resolve().parent
EXPERIMENTS=HERE.parent
LAB=EXPERIMENTS.parent
BASE=EXPERIMENTS/"025-mister-adapter"
MANIFEST=json.loads((BASE/"template-manifest.json").read_text())
TARGET="5CSEBA6U23I7"
SOURCES={
    "Template.sv":HERE/"rtl/mister_emu.sv",
    "rtl/fpgalab_cpu816.sv":EXPERIMENTS/"098-65c816-decimal-fit/rtl/cpu816.sv",
    "rtl/fpgalab_frame816.sv":EXPERIMENTS/"098-65c816-decimal-fit/rtl/frame816.sv",
    "rtl/fpgalab_console816.sv":EXPERIMENTS/"090-65c816-memory-netplay/rtl/console816.sv",
    "rtl/fpgalab_hybrid_rollback.sv":EXPERIMENTS/"009-hybrid-state/rtl/hybrid_rollback.sv",
    "rtl/fpgalab_pool_adapter.sv":EXPERIMENTS/"022-bounded-console-pool/rtl/pool_adapter.sv",
    "rtl/fpgalab_pooled_undo.sv":EXPERIMENTS/"021-shared-page-pool/rtl/pooled_undo.sv",
    "rtl/fpgalab_memory_arbiter.sv":EXPERIMENTS/"010-instruction-core/rtl/memory_arbiter.sv",
    "rtl/fpgalab_console_ram.sv":EXPERIMENTS/"016-synthesis-baseline/rtl/console_ram.sv",
    "rtl/fpgalab_diagnostic.sv":HERE/"rtl/diagnostic.sv",
    "rtl/fpgalab_diagnostic_video.sv":HERE/"rtl/diagnostic_video.sv",
}

def digest(data):return hashlib.sha256(data).hexdigest()
def jsonwrite(path,value):path.write_text(json.dumps(value,indent=2,sort_keys=True)+"\n")
def verified_file(path):
    if not path.is_file() or path.is_symlink() or path.resolve()!=path:
        raise ValueError(f"non-regular or symlink source: {path}")
    return path.read_bytes()

def verify_template(source):
    pinned={}
    for name,expected in MANIFEST["files"].items():
        data=verified_file(source/name)
        if digest(data)!=expected:raise ValueError(f"pinned framework mismatch: {name}")
        pinned[name]=data
    sys_tcl=pinned["sys/sys.tcl"].decode()
    sys_sdc=pinned["sys/sys_top.sdc"].decode()
    sys_top=pinned["sys/sys_top.v"].decode()
    sys_qip=pinned["sys/sys.qip"].decode()
    qsf=pinned["Template.qsf"].decode()
    required=((sys_tcl,f"-name DEVICE {TARGET}"),(sys_tcl,"PIN_Y13 -to FPGA_CLK2_50"),
        (sys_tcl,'-name IO_STANDARD "3.3-V LVTTL" -to FPGA_CLK2_50'),
        (sys_sdc,'create_clock -period "50.0 MHz"  [get_ports FPGA_CLK2_50]'),
        (sys_top,".CLK_50M(FPGA_CLK2_50)"),(sys_top,".RESET(reset)"),
        (sys_qip,"sys_top.sdc"),(qsf,"TOP_LEVEL_ENTITY sys_top"),(qsf,"source sys/sys.tcl"),
        (qsf,"source sys/sys_analog.tcl"),(qsf,"source files.qip"))
    for text,token in required:
        if token not in text:raise ValueError(f"missing required platform constraint: {token}")
    return pinned

def prepare(source,output):
    source=source.resolve(strict=True)
    if output.exists() or output.is_symlink():raise ValueError("output must be new")
    output=output.resolve()
    if output==LAB or LAB in output.parents or output==source or source in output.parents or output in source.parents:
        raise ValueError("output must be outside both source trees")
    pinned=verify_template(source)
    lab_bytes={name:verified_file(path) for name,path in SOURCES.items()}
    qsf=pinned["Template.qsf"].decode()
    for old,new in (("TIMEQUEST_MULTICORNER_ANALYSIS OFF","TIMEQUEST_MULTICORNER_ANALYSIS ON"),
                    ("NUM_PARALLEL_PROCESSORS ALL","NUM_PARALLEL_PROCESSORS 2")):
        if qsf.count(old)!=1:raise ValueError(f"unexpected template assignment {old}")
        qsf=qsf.replace(old,new,1)
    # Use only the pinned board framework and selected original lab logic.
    # Do not add pin assignments or exceptions to the core SDC.
    prepared={**pinned,**lab_bytes,
        "Template.qsf":qsf.encode(),
        "files.qip":("\n".join(["set_global_assignment -name SDC_FILE Template.sdc"]+
                [f"set_global_assignment -name SYSTEMVERILOG_FILE {name}" for name in SOURCES])+"\n").encode()}
    output.mkdir(parents=True)
    for name,data in prepared.items():
        target=output/name;target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(data)
    preserved={name:digest(data) for name,data in pinned.items() if name not in ("Template.sv","Template.qsf","files.qip")}
    jsonwrite(output/"FPGALAB_BUILD_MANIFEST.json",{
        "candidate":"099-mister-65c816-diagnostic","parent_cpu":"098-65c816-decimal-fit",
        "template_revision":MANIFEST["revision"],"device":TARGET,"top_level":"sys_top",
        "core_clock":"FPGA_CLK2_50 / PIN_Y13 / 50 MHz / 3.3-V LVTTL",
        "video":"same core clock, divide-by-two pixel clock enable",
        "preserved_framework_sha256":preserved,
        "local_sources":{name:digest(data) for name,data in lab_bytes.items()},
        "changed_project_sha256":{name:digest(prepared[name]) for name in ("Template.qsf","files.qip")},
        "multicorner":True,"compile_workers":2,"status":"prepare-only, no Quartus build or board access",
        "hardware_qualified":False,"programming_allowed":False})
    print(f"Prepared {len(preserved)} unchanged pinned files, {len(lab_bytes)} lab sources, 2 project metadata changes.")
    return output

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("template",type=Path);p.add_argument("output",type=Path)
    a=p.parse_args()
    try:prepare(a.template,a.output)
    except (ValueError,OSError) as err:p.error(str(err))
