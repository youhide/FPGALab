#!/usr/bin/env python3
"""Validate actual source handoff and unchanged framework bytes."""
import hashlib,json,re,sys
from pathlib import Path
def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()
p=Path(sys.argv[1]);upstream=Path(sys.argv[2])
m=json.loads((p/"FPGALAB_BUILD_MANIFEST.json").read_text())
v=json.loads((p/"FPGALAB_VENDOR_INPUT.json").read_text())
e=json.loads((p/"FPGALAB_VENDOR_EVIDENCE.json").read_text())
assert m["candidate"]==v["candidate"]=="099-mister-65c816-diagnostic"
assert m["parent_cpu"]=="098-65c816-decimal-fit"
assert m["hardware_qualified"] is v["hardware_qualified"] is e["hardware_qualified"] is False
assert m["programming_allowed"] is v["programming_allowed"] is e["programming_allowed"] is False
assert e["stage"]=="prepared_only" and e["tool_version"] is None and not (p/"output_files").exists()
assert m["device"]==v["device"]=="5CSEBA6U23I7"
assert m["core_clock"]=="FPGA_CLK2_50 / PIN_Y13 / 50 MHz / 3.3-V LVTTL"
assert m["multicorner"] and v["multicorner"] and m["compile_workers"]==v["compile_workers"]==2
for name,expected in m["preserved_framework_sha256"].items():
    assert digest(p/name)==expected==digest(upstream/name),name
for name,expected in {**m["local_sources"],**m["changed_project_sha256"],**v["input_sha256"]}.items():
    assert digest(p/name)==expected,name
assert digest(p/"rtl/fpgalab_cpu816.sv")==digest(Path("../098-65c816-decimal-fit/rtl/cpu816.sv"))
assert digest(p/"rtl/fpgalab_frame816.sv")==digest(Path("../098-65c816-decimal-fit/rtl/frame816.sv"))
old=(upstream/"Template.qsf").read_bytes()
new=old.replace(b"TIMEQUEST_MULTICORNER_ANALYSIS OFF",b"TIMEQUEST_MULTICORNER_ANALYSIS ON",1).replace(b"NUM_PARALLEL_PROCESSORS ALL",b"NUM_PARALLEL_PROCESSORS 2",1)
assert (p/"Template.qsf").read_bytes()==new
qip=(p/"files.qip").read_text().splitlines()
assert qip[0]=="set_global_assignment -name SDC_FILE Template.sdc"
assert set(line.split()[-1] for line in qip[1:])==set(m["local_sources"])
assert len(qip)==len(m["local_sources"])+1
assert (p/"Template.sdc").read_bytes()==(upstream/"Template.sdc").read_bytes()
wrapper=(p/"Template.sv").read_text()
used=set(re.findall(r"\.(\w+)\(",wrapper.split("framework_io(",1)[1].split(");",1)[0]))
header=(p/"sys/hps_io.sv").read_text().split("module hps_io",1)[1].split(");",1)[0]
ports=set(re.findall(r"(?:input|output|inout)\s+(?:reg\s+)?(?:\[[^]]+\]\s+)?(\w+)",header))
assert used<=ports,sorted(used-ports)
assert ".EXT_BUS(extension_unused)" in wrapper
assert "assign extension_unused[32]=1'b0;" in wrapper
assert "assign extension_unused[15:0]=16'b0;" in wrapper
assert "assign gamma_unused[21]=1'b0;" in wrapper
print(f"PASS {len(m['preserved_framework_sha256'])} exact framework files, {len(m['local_sources'])} exact lab sources, {len(v['input_sha256'])} vendor inputs, {len(used)} actual HPS named ports; only two project metadata changes")
