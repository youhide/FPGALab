#!/usr/bin/env python3
import hashlib,json,pathlib,re,sys
root=pathlib.Path(sys.argv[1])
rc=int((root/'exit.txt').read_text())
log=(root/'route.log').read_text()
samples=[{"mhz":float(m[0]), "met_target":m[1]=="PASS"} for m in re.findall(r"Max frequency for clock '[^']+': ([\d.]+) MHz \((PASS|FAIL) at 50\.00 MHz\)",log)]
rep=root/'report.json'; report=json.loads(rep.read_text()) if rep.exists() else None
candidate=root/'candidate.rbf'
passed=rc==0 and bool(samples) and all(s['met_target'] for s in samples) and 'Program finished normally.' in log and candidate.is_file() and report is not None and bool(report['fmax']) and all(v['achieved']>=50 for v in report['fmax'].values())
if not passed: candidate.unlink(missing_ok=True)
print(json.dumps({"seed":1,"exit_code":rc,"accepted":passed,"timing_samples":samples,"utilization":{k:v['used'] for k,v in report['utilization'].items()} if report else None,"rbf_sha256":hashlib.sha256(candidate.read_bytes()).hexdigest() if passed else None},indent=2,sort_keys=True))
