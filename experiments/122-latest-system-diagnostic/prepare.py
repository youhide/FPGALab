#!/usr/bin/env python3
"""Source-only latest diagnostic, using pinned official MiSTer framework."""
import argparse,hashlib,importlib.util,json,shlex,subprocess,sys,tempfile
from pathlib import Path
HERE=Path(__file__).resolve().parent
EXPERIMENTS=HERE.parent
LAB=EXPERIMENTS.parent
spec=importlib.util.spec_from_file_location("pinned",EXPERIMENTS/"099-mister-65c816-diagnostic/prepare.py")
pinned=importlib.util.module_from_spec(spec);spec.loader.exec_module(pinned)
def digest(data):return hashlib.sha256(data).hexdigest()
def prepare(source,output):
    source=source.resolve(strict=True)
    if output.exists() or output.is_symlink():raise ValueError("output must be new")
    output=output.resolve()
    if output==LAB or LAB in output.parents or output==source or source in output.parents or output in source.parents:
        raise ValueError("output must be outside both source trees")
    framework=pinned.verify_template(source)
    source_text=(HERE/"sources.sh").read_text().strip()
    if not source_text.startswith("sources=(") or not source_text.endswith(")"):raise ValueError("invalid source list")
    inputs={"Template.sv":HERE/"rtl/mister_emu.sv","rtl/latest_screen.sv":HERE/"rtl/latest_screen.sv"}
    for token in shlex.split(source_text[9:-1]):
        original=(HERE/token).resolve(strict=True)
        if LAB not in original.parents:raise ValueError("source outside lab")
        target="rtl/"+original.name
        if target in inputs:raise ValueError("duplicate source basename")
        inputs[target]=original
    local={name:pinned.verified_file(path) for name,path in inputs.items()}
    with tempfile.TemporaryDirectory() as tmp:
        rom=Path(tmp)/"voice.hex"
        subprocess.run([sys.executable,str(EXPERIMENTS/"121-snes-live-voice/generate_voice.py"),str(rom)],check=True)
        local["voice.hex"]=rom.read_bytes()
    qsf=framework["Template.qsf"].decode()
    for old,new in (("TIMEQUEST_MULTICORNER_ANALYSIS OFF","TIMEQUEST_MULTICORNER_ANALYSIS ON"),
                    ("NUM_PARALLEL_PROCESSORS ALL","NUM_PARALLEL_PROCESSORS 2")):
        if qsf.count(old)!=1:raise ValueError("unexpected template setting")
        qsf=qsf.replace(old,new,1)
    qip=("\n".join(["set_global_assignment -name SDC_FILE Template.sdc"]+
                    [f"set_global_assignment -name SYSTEMVERILOG_FILE {name}" for name in inputs])+"\n").encode()
    prepared={**framework,**local,"Template.qsf":qsf.encode(),"files.qip":qip}
    output.mkdir(parents=True)
    for name,data in prepared.items():
        target=output/name;target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(data)
    preservation={name:digest(data) for name,data in framework.items()
                  if name not in ("Template.sv","Template.qsf","files.qip")}
    pinned.jsonwrite(output/"FPGALAB_BUILD_MANIFEST.json",{
        "candidate":"122-latest-system-diagnostic","template_revision":pinned.MANIFEST["revision"],
        "device":pinned.TARGET,"top_level":"sys_top","clock":"FPGA_CLK2_50 / PIN_Y13 / 50MHz",
        "preserved_framework_sha256":preservation,"local_sources":{name:digest(data) for name,data in local.items()},
        "changed_project_sha256":{name:digest(prepared[name]) for name in ("Template.qsf","files.qip")},
        "multicorner":True,"compile_workers":2,"hardware_qualified":False,"programming_allowed":False,
        "status":"source preparation only; no vendor fitter or board programming"})
    print(f"Verified {len(framework)} pinned framework files; preserved {len(preservation)}, added {len(local)} original inputs.")
    return output
if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("template",type=Path);p.add_argument("output",type=Path);a=p.parse_args()
    try:prepare(a.template,a.output)
    except (ValueError,OSError) as e:p.error(str(e))
