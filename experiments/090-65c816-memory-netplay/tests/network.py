#!/usr/bin/env python3
"""Independent live RTL console processes over a local impaired UDP link."""
import collections
import heapq
import json
import random
import socket
import struct
import subprocess
import sys
import threading
import time

WINDOW=4
FRAMES=32
NO_INPUT=0xffffffff
PACKET=struct.Struct("!4sIBIIB")
SESSION=90090


def player_input(frame,ident):
    # Distinct, deterministic streams whose low/high bits exercise both
    # target choices and both interrupt lines.
    return ((frame*13+ident*3) ^ (frame//4)) & 3


def reference(end):
    ram=[(i*0x9e3779b9)&0xffffffff for i in range(4096)]
    prior_a=0
    pending=0
    def update(index,value):
        ram[index]=(ram[index]&0xffff0000)|(value&0xffff)
    for frame in range(end):
        if pending&2:
            update(2048,ram[2048]+32)
            ram[126]=(ram[126]&0xffff)|(prior_a<<16)
            ram[127]=0x00800004
        if pending&1:
            update(2048,ram[2048]+16)
            ram[126]=(ram[126]&0xffff)|(prior_a<<16)
            ram[127]=0x00800100
        a,b=player_input(frame,0),player_input(frame,1)
        target=2051 if b&1 else 2050
        update(2049,0x200c if b&1 else 0x2008)
        update(target,ram[target]+a+4*b)
        update(2052,ram[2052]+1)
        prior_a=ram[target]&0xffff
        pending=b
    cpu=0x000400008000200001ff000000000000 | (end<<16) | prior_a
    return (pending<<158)|(cpu<<32)|end,ram


class Sim:
    def __init__(self,binary):
        self.proc=subprocess.Popen([binary],stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True,bufsize=1)
        assert self.read()==["READY"]
    def read(self):
        line=self.proc.stdout.readline()
        if not line:
            raise RuntimeError("RTL process terminated")
        return line.split()
    def command(self,op,a,b,target,player,value,floor):
        self.proc.stdin.write(f"C {op} {a} {b} {target} {player} {value} {floor}\n")
        self.proc.stdin.flush()
        response=self.read()
        assert response[0]=="OK",response
        return int(response[3])
    def snapshot(self):
        self.proc.stdin.write("D\n");self.proc.stdin.flush()
        result=self.read()
        assert len(result)==4099 and result[0]=="STATE"
        return int(result[1],16),int(result[2]),[int(v,16) for v in result[3:]]
    def close(self):
        if self.proc.poll() is None:
            try:
                self.proc.stdin.write("Q\n");self.proc.stdin.flush()
                self.proc.wait(timeout=2)
            except (BrokenPipeError,subprocess.TimeoutExpired):
                self.proc.kill();self.proc.wait()
        self.proc.stdin.close();self.proc.stdout.close()


class Peer:
    def __init__(self,ident,binary,relay,stop):
        self.ident=ident
        self.rtl=Sim(binary)
        self.sock=socket.socket(socket.AF_INET,socket.SOCK_DGRAM)
        self.sock.bind(("127.0.0.1",0));self.sock.setblocking(False)
        self.relay=relay;self.stop=stop
        self.head=self.confirmed=self.remote_ack=self.receive_next=0
        self.remote={};self.used={};self.local={}
        self.prediction=0;self.stats=collections.Counter()
        self.done=threading.Event();self.error=None
        self.checkpoints=[];self.checkpoint_times=[]
    def pump(self):
        while True:
            try: raw,source=self.sock.recvfrom(256)
            except BlockingIOError: return
            if len(raw)!=PACKET.size or source!=self.relay:
                self.stats["invalid"]+=1;continue
            magic,session,sender,ack,frame,value=PACKET.unpack(raw)
            if magic!=b"FC90" or session!=SESSION or sender!=1-self.ident or ack>self.head or value>3 or (frame==NO_INPUT and value!=0):
                self.stats["invalid"]+=1;continue
            if frame!=NO_INPUT:
                if frame in self.remote:
                    if self.remote[frame]!=value:
                        self.stats["conflict"]+=1;continue
                    self.stats["duplicate"]+=1
                elif not self.confirmed<=frame<min(FRAMES,self.confirmed+WINDOW):
                    self.stats["out_of_window"]+=1
                else:
                    self.remote[frame]=value;self.stats["received"]+=1
                    if frame in self.used and self.used[frame]!=value:
                        assert self.confirmed<=frame<self.head
                        pages=self.rtl.command(2,0,0,frame,sender,value,self.confirmed)
                        self.used[frame]=value;self.stats["corrections"]+=1
                        self.stats["replayed"]+=self.head-frame
                        self.stats["peak_pages"]=max(self.stats["peak_pages"],pages)
            self.remote_ack=max(self.remote_ack,ack)
            for old in list(self.local):
                if old<self.remote_ack: del self.local[old]
            while self.receive_next in self.remote: self.receive_next+=1
    def transmit(self):
        for frame,value in list(self.local.items()) or [(NO_INPUT,0)]:
            self.sock.sendto(PACKET.pack(b"FC90",SESSION,self.ident,self.receive_next,frame,value),self.relay)
            self.stats["sent"]+=1
    def confirm(self):
        while self.confirmed<self.head and self.confirmed in self.remote:
            assert self.used.pop(self.confirmed)==self.remote[self.confirmed]
            self.prediction=self.remote[self.confirmed]
            self.confirmed+=1
            for old in list(self.remote):
                if old<self.confirmed-WINDOW:del self.remote[old]
    def step(self):
        frame=self.head
        own=player_input(frame,self.ident)
        remote=self.remote.get(frame,self.prediction)
        self.local[frame]=own;self.used[frame]=remote
        self.stats["predicted"]+=int(frame not in self.remote)
        a,b=(own,remote) if self.ident==0 else (remote,own)
        pages=self.rtl.command(1,a,b,0,0,0,self.confirmed)
        self.head+=1
        self.stats["peak_pages"]=max(self.stats["peak_pages"],pages)
        self.stats["peak_window"]=max(self.stats["peak_window"],self.head-self.confirmed)
    def run(self,epoch):
        last_capture=0
        next_send=next_step=epoch
        try:
            while not self.stop.is_set():
                now=time.monotonic()
                if now-epoch>70: raise TimeoutError("peer deadline")
                self.pump();self.confirm()
                boundary=self.head>last_capture and self.head%WINDOW==0
                if boundary and self.confirmed==self.head:
                    state,frame,ram=self.rtl.snapshot()
                    exp_state,exp_ram=reference(frame)
                    assert frame==self.head and state==exp_state,(self.ident,frame,hex(state),hex(exp_state))
                    assert ram==exp_ram,(self.ident,frame,next(i for i,(a,b) in enumerate(zip(ram,exp_ram)) if a!=b))
                    self.checkpoints.append(frame);self.checkpoint_times.append(time.monotonic()-epoch)
                    self.stats["ram_words"]+=len(ram)
                    last_capture=self.head;boundary=False
                if self.head==FRAMES and self.confirmed==FRAMES and self.remote_ack==FRAMES:
                    self.done.set()
                now=time.monotonic()
                if now>=next_send:
                    self.transmit();next_send=now+0.006
                if self.head<FRAMES and now>=next_step:
                    if not boundary and self.head-self.confirmed<WINDOW and self.head-self.remote_ack<WINDOW:
                        self.step();self.transmit()
                    else:self.stats["stalls"]+=1
                    next_step=now+(0.002,0.013)[self.ident]
                time.sleep(0.0005)
        except BaseException as exc:
            self.error=exc;self.stop.set()
    def close(self):
        self.rtl.close();self.sock.close()


def run(binary,seed):
    relay=socket.socket(socket.AF_INET,socket.SOCK_DGRAM)
    relay.bind(("127.0.0.1",0));relay.setblocking(False)
    stop=threading.Event()
    peers=[Peer(i,binary,relay.getsockname(),stop) for i in range(2)]
    addresses=[p.sock.getsockname() for p in peers]
    rng=random.Random(seed);queue=[];sequence=0;stats=collections.Counter()
    epoch=time.monotonic()
    # A wrong-session packet from the relay itself must not enter the
    # deterministic input window. No authentication is claimed here.
    for ident,address in enumerate(addresses):
        relay.sendto(PACKET.pack(b"FC90",SESSION+1,1-ident,0,0,3),address)
    last_delivered={address:0 for address in addresses}
    threads=[threading.Thread(target=p.run,args=(epoch,),daemon=True) for p in peers]
    for t in threads:t.start()
    try:
        while not stop.is_set():
            if all(p.done.is_set() for p in peers):break
            if time.monotonic()-epoch>70:raise TimeoutError("relay deadline")
            while True:
                try:raw,source=relay.recvfrom(256)
                except BlockingIOError:break
                if source not in addresses:continue
                stats["attempted"]+=1
                if rng.random()<0.18:
                    stats["dropped"]+=1;continue
                copies=2 if rng.random()<0.20 else 1
                if copies==2:stats["duplicated"]+=1
                for _ in range(copies):
                    sequence+=1
                    # A jittered relay deliberately reorders ordinary packets.
                    delay=rng.uniform(0.004,0.034)
                    heapq.heappush(queue,(time.monotonic()+delay,sequence,raw,addresses[1-addresses.index(source)]))
            now=time.monotonic()
            while queue and queue[0][0]<=now:
                _,order,raw,destination=heapq.heappop(queue)
                if order<last_delivered[destination]:stats["reordered"]+=1
                last_delivered[destination]=max(last_delivered[destination],order)
                relay.sendto(raw,destination);stats["delivered"]+=1
            time.sleep(.001)
        if any(p.error for p in peers):raise next(p.error for p in peers if p.error)
        assert all(p.done.is_set() for p in peers)
        for p in peers:assert p.checkpoints==list(range(WINDOW,FRAMES+1,WINDOW))
        assert sum(p.stats["corrections"] for p in peers)>0
        assert all(p.stats["peak_window"]<=WINDOW and p.stats["peak_pages"]<=8 for p in peers)
        assert stats["dropped"]>0 and stats["duplicated"]>0 and stats["reordered"]>0
        assert all(p.stats["invalid"]>=1 for p in peers)
        print("PASS",json.dumps({"seed":seed,"network":dict(stats),"peers":[dict(p.stats) for p in peers],"max_checkpoint_skew_ms":round(1000*max(abs(a-b) for a,b in zip(peers[0].checkpoint_times,peers[1].checkpoint_times)),1)},sort_keys=True),flush=True)
    finally:
        stop.set()
        for t in threads:t.join(timeout=3)
        for p in peers:p.close()
        relay.close()


if __name__=="__main__":
    for seed in (90,190):run(sys.argv[1],seed)
