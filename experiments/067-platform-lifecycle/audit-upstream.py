#!/usr/bin/env python3
"""Verify pinned integration anchors; do not patch or execute upstream code."""
import hashlib,pathlib,re,sys
root=pathlib.Path(sys.argv[1])
hashes={
'main.cpp':'baca43e16082f7bd0038330ca5490ec5de6e3c9e5f4abaccdb9e2daa2cc8aecb',
'scheduler.cpp':'1ecb8206d526f01a9606f79976ef0d0f7eb6e54ed5337ddb59cb41d19c7485be',
'fpga_io.cpp':'35ba9cc6fc20889b6b2a8547258d32c366c00c55e3d402664b619167645eccb2',
'user_io.cpp':'2eb26810fad59cd657f8f5a878436b2b7a9613a780d699daa4845d411b602905',
'offload.cpp':'021a3bb911fd8225dec2335a7caf7898c9555755c90113a3a7346521d86f3c24'}
d={}
for f,h in hashes.items():
 b=(root/f).read_bytes();assert hashlib.sha256(b).hexdigest()==h,f
 d[f]=b.decode()
m=d['main.cpp'];s=d['scheduler.cpp'];fp=d['fpga_io.cpp'];u=d['user_io.cpp'];off=d['offload.cpp']
assert m.count('user_io_poll();')==1 and '#ifdef USE_SCHEDULER' in m and 'fpga_wait_to_reset();' in m
assert s.count('user_io_poll();')==1 and 'scheduler_co_poll' in s and 'scheduler_wait_fpga_ready();' in s and 'scheduler_yield();' in s
for name in ('int fpga_load_rbf(', 'void fpga_core_reset(', 'void fpga_wait_to_reset('):assert fp.count(name)==1
status=u.split('void user_io_status_set(',1)[1].split('int user_io_status_save(',1)[0]
buttons=u.split('void user_io_send_buttons(',1)[1].split('int user_io_get_kbd_reset(',1)[0]
assert 'cur_status[s]' in status and 'UIO_SET_STATUS2' in status
assert 'kbd_reset || kbd_reset_ovr' in buttons and 'map &= ~BUTTON2' in buttons and 'UIO_BUT_SW' in buttons
assert 'pthread_create' in off and 'current_work->handler()' in off
print('PASS: five pinned sources; both scheduler/non-scheduler owner loop anchors, three reset/reload entries, status and button transmissions, separate work thread identified')
