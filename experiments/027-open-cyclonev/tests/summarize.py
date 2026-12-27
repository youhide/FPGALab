import hashlib
import json
import pathlib
import sys

root = pathlib.Path(sys.argv[1])
results = {}
for design, pins in [('blink', ['V11', 'W15']), ('selftest', ['V11', 'AH17', 'W15', 'AA24'])]:
    report = json.loads((root / f'{design}-report.json').read_text())
    data = (root / f'{design}.rbf').read_bytes()
    log = (root / f'{design}-route.log').read_text()
    assert 'Program finished normally.' in log
    assert all(f'to pin PIN_{pin} ' in log for pin in pins)
    assert len(data) > 0
    assert len(report['fmax']) == 1
    timing = next(iter(report['fmax'].values()))
    assert timing['constraint'] == 50 and timing['achieved'] >= 50
    results[design] = {
        'fmax_mhz': round(timing['achieved'], 3),
        'constraint_mhz': timing['constraint'],
        'used_cells': {k: v['used'] for k, v in report['utilization'].items()},
        'rbf_bytes': len(data),
        'rbf_sha256': hashlib.sha256(data).hexdigest(),
    }
print(json.dumps(results, indent=2, sort_keys=True))
