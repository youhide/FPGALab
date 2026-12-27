#!/usr/bin/env python3
"""Read-only audit of one pinned upstream source file; no device access."""
import hashlib,pathlib,re,sys
data=pathlib.Path(sys.argv[1]).read_bytes()
assert hashlib.sha256(data).hexdigest()=='35ba9cc6fc20889b6b2a8547258d32c366c00c55e3d402664b619167645eccb2'
source=data.decode()
body=source.split('uint16_t fpga_spi(uint16_t word)',1)[1].split('uint16_t fpga_spi_fast',1)[0]
assert len(re.findall(r'\bdo\b[\s\S]*?\bwhile\s*\(',body))==2
assert 'SSPI_ACK' in body and 'fpga_wait_to_reset()' in body
assert not re.search(r'\b(?:timeout|deadline|GetTimer|CheckTimer)\b',body,re.I)
print('PASS: pinned source has two ACK wait loops without a deadline; readiness loss follows reset path')
