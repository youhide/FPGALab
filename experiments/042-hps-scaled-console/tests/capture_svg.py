#!/usr/bin/env python3
"""Check actual 4x4 replication and render the captured scanout."""
import pathlib,sys,subprocess,tempfile
pixels=list(map(int,pathlib.Path(sys.argv[1]).read_text().split()))
assert len(pixels)==640*480
small=[]
for y in range(120):
 for x in range(160):
  v=pixels[(y*4)*640+x*4]
  assert all(pixels[(y*4+dy)*640+x*4+dx]==v for dy in range(4) for dx in range(4))
  small.append(v)
with tempfile.TemporaryDirectory() as t:
 p=pathlib.Path(t)/'pixels.txt';p.write_text('\n'.join(map(str,small)))
 subprocess.run([sys.executable,str(pathlib.Path(__file__).resolve().parents[2]/'029-console-selftest/tests/capture_svg.py'),str(p),sys.argv[2]],check=True)
