import hashlib
import json
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
runs = []
for key in (1, 2, 3, "registered"):
    seed = 1 if key == "registered" else key
    rc = int((root / f'exit-{key}.txt').read_text().split()[-1])
    log = (root / f'route-{key}.log').read_text()
    samples = [
        {'mhz': float(m[0]), 'met_target': m[1] == 'PASS'}
        for m in re.findall(r"Max frequency for clock '[^']+': ([\d.]+) MHz \((PASS|FAIL) at 50\.00 MHz\)", log)
    ]
    report_path = root / f'report-{key}.json'
    report = json.loads(report_path.read_text()) if report_path.exists() else None
    candidate = root / f'candidate-{key}.rbf'
    accepted = rc == 0 and bool(samples) and all(s['met_target'] for s in samples) and 'Program finished normally.' in log
    if accepted:
        assert candidate.is_file()
        assert report and min(x['achieved'] for x in report['fmax'].values()) >= 50
    else:
        # A nonzero exit may still have produced a bitstream. Never retain it.
        candidate.unlink(missing_ok=True)
    runs.append({
        'variant': 'registered' if key == 'registered' else 'baseline', 'seed': seed, 'exit_code': rc, 'timing_samples': samples,
        'accepted': accepted,
        'utilization': {k: v['used'] for k, v in report['utilization'].items()} if report else None,
        'rbf_sha256': hashlib.sha256(candidate.read_bytes()).hexdigest() if accepted else None,
    })
print(json.dumps(runs, sort_keys=True, indent=2))
