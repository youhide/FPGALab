#!/usr/bin/env python3
"""Independently paced live RTL peers over a locally impaired UDP relay."""
import collections
import heapq
import json
import os
import random
import socket
import struct
import sys
import threading
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "014-network-console" / "tests"))
from network import Peer, Reference, WINDOW  # reuse the console test adapter and independent oracle

FRAMES = 32
PACKET = struct.Struct("!4sIBIIB")
NO_INPUT = 0xffffffff
SESSION = 1501
INTERVAL = 0.008
DEADLINE = 70


class Endpoint:
    def __init__(self, ident, binary, relay_address, stop):
        self.ident = ident
        self.rtl = Peer(ident, binary, SESSION, collections.Counter())
        self.socket = self.rtl.socket
        self.socket.setblocking(False)
        self.relay_address = relay_address
        self.stop = stop
        self.local = {}
        self.remote = {}
        self.used = {}
        self.head = self.confirmed = self.remote_ack = self.receive_next = 0
        self.prediction = 0
        self.stats = collections.Counter()
        self.records = []
        self.trace = []
        self.done = threading.Event()
        self.error = None
        self.rng = random.Random(1500 + ident)

    def pump(self):
        while True:
            try:
                data, address = self.socket.recvfrom(128)
            except BlockingIOError:
                break
            if address != self.relay_address or len(data) != PACKET.size:
                self.stats["invalid"] += 1
                continue
            magic, session, sender, ack, f, value = PACKET.unpack(data)
            if (magic != b"FC15" or session != SESSION or sender != 1 - self.ident
                    or ack > self.head or value > 3 or (f == NO_INPUT and value != 0)):
                self.stats["invalid"] += 1
                continue
            if f != NO_INPUT:
                if f in self.remote:
                    if self.remote[f] != value:
                        self.stats["conflict"] += 1
                        continue
                    self.stats["duplicate"] += 1
                elif f < self.confirmed or f >= min(FRAMES, self.confirmed + WINDOW):
                    self.stats["out_of_window"] += 1
                    # The sender retains and will resend this input if it was not acknowledged.
                else:
                    self.remote[f] = value
                    self.stats["accepted"] += 1
                    if f in self.used and self.used[f] != value:
                        assert self.confirmed <= f < self.head
                        self.rtl.host(2, frame=f, player=sender, value=value)
                        self.used[f] = value
                        self.stats["corrections"] += 1
                        self.stats["replayed"] += self.head - f
            self.remote_ack = max(self.remote_ack, ack)
            for old in list(self.local):
                if old < self.remote_ack:
                    del self.local[old]
            while self.receive_next in self.remote:
                self.receive_next += 1

    def transmit(self):
        # Retransmit only insufficiently acknowledged inputs, plus a cumulative ACK.
        # The ack-only packet keeps the reverse direction live after inputs are exhausted.
        outgoing = list(self.local.items()) or [(NO_INPUT, 0)]
        for f, value in outgoing:
            self.socket.sendto(PACKET.pack(b"FC15", SESSION, self.ident,
                                         self.receive_next, f, value), self.relay_address)
            self.stats["sent"] += 1
        self.stats["peak_unacked"] = max(self.stats["peak_unacked"], len(self.local))

    def step(self):
        f = self.head
        own = self.rng.randrange(4)
        self.local[f] = own
        remote = self.remote.get(f, self.prediction)
        self.used[f] = remote
        a, b = (own, remote) if self.ident == 0 else (remote, own)
        self.rtl.host(1, a, b)
        self.head += 1
        self.stats["predicted"] += int(f not in self.remote)
        self.stats["peak_speculation"] = max(self.stats["peak_speculation"], self.head - self.confirmed)

    def confirm(self):
        while self.confirmed < self.head and self.confirmed in self.remote:
            f = self.confirmed
            assert self.used.pop(f) == self.remote[f]
            assert self.rtl.send(f"C {f}") == ["OK", str(f + 1)]
            self.prediction = self.remote[f]
            self.confirmed += 1
            for old in list(self.remote):
                if old < self.confirmed - WINDOW:
                    del self.remote[old]
        assert len(self.remote) <= 2 * WINDOW

    def capture(self):
        reg, mem_frame, confirmed, events, allowed, ram = self.rtl.state()
        assert mem_frame == confirmed == self.head and allowed
        result = self.rtl.send("P")
        assert result[:2] == ["RASTER", str(self.head)]
        pixels = bytes(int(c, 16) for c in result[2])
        result = self.rtl.read()
        assert result[0] == "PCM"
        pcm = [tuple(map(int, x.split(","))) for x in result[2:]]
        assert len(pcm) == int(result[1])
        self.records.append((reg, ram, pixels, pcm, events))
        self.stats["rasters"] += 1

    def run(self, epoch):
        next_send = next_step = time.monotonic()
        period = (0.003, 0.017)[self.ident]
        last_capture = 0
        try:
            while not self.stop.is_set():
                now = time.monotonic()
                if now - epoch > DEADLINE:
                    raise TimeoutError("peer did not converge before deadline")
                self.pump()
                self.confirm()
                at_boundary = self.head > last_capture and self.head % WINDOW == 0
                if at_boundary and self.confirmed == self.head:
                    # This capture is local; no barrier or command from the other peer.
                    self.capture()
                    last_capture = self.head
                    self.trace.append([round((time.monotonic() - epoch) * 1000), self.head])
                    at_boundary = False
                if self.head == FRAMES and self.confirmed == FRAMES and self.remote_ack == FRAMES:
                    self.done.set()
                now = time.monotonic()
                if now >= next_send:
                    self.transmit()
                    next_send = now + INTERVAL
                if self.head < FRAMES and now >= next_step:
                    if (not at_boundary and self.head - self.confirmed < WINDOW
                            and self.head - self.remote_ack < WINDOW):
                        self.step()
                        self.transmit()
                    else:
                        self.stats["stall_ticks"] += 1
                    next_step = now + period
                time.sleep(0.001)
        except BaseException as exc:
            self.error = exc
            self.stop.set()


def run(binary):
    relay = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    relay.bind(("127.0.0.1", 0))
    relay.setblocking(False)
    stop = threading.Event()
    peers = [Endpoint(p, binary, relay.getsockname(), stop) for p in range(2)]
    addresses = [p.socket.getsockname() for p in peers]
    stats = collections.Counter()
    rng = random.Random(1515)
    queue = []
    order = 0
    epoch = time.monotonic()
    workers = [threading.Thread(target=p.run, args=(epoch,)) for p in peers]
    for worker in workers:
        worker.start()
    try:
        while not stop.is_set() and not all(p.done.is_set() for p in peers):
            if time.monotonic() - epoch > DEADLINE:
                raise TimeoutError("relay deadline")
            while True:
                try:
                    payload, address = relay.recvfrom(128)
                except BlockingIOError:
                    break
                assert address in addresses
                sender = addresses.index(address)
                stats["ingress"] += 1
                # A brief one-way blackout plus probabilistic loss.
                if (sender == 0 and time.monotonic() - epoch < 0.20) or rng.randrange(5) == 0:
                    stats["dropped"] += 1
                    continue
                delay = rng.uniform(0.003, 0.034)
                order += 1
                heapq.heappush(queue, (time.monotonic() + delay, order, 1 - sender, payload))
                if rng.randrange(7) == 0:
                    order += 1
                    heapq.heappush(queue, (time.monotonic() + delay + 0.011, order, 1 - sender, payload))
                    stats["duplicate_scheduled"] += 1
            now = time.monotonic()
            while queue and queue[0][0] <= now:
                _, _, target, payload = heapq.heappop(queue)
                relay.sendto(payload, addresses[target])
                stats["delivered"] += 1
            time.sleep(0.001)
    finally:
        stop.set()
        for worker, peer in zip(workers, peers):
            worker.join(timeout=8)
            if worker.is_alive():
                peer.rtl.process.kill()
                worker.join(timeout=2)
        relay.close()
        for peer in peers:
            peer.rtl.close()
    for peer in peers:
        if peer.error:
            raise peer.error
        assert peer.done.is_set() and peer.head == peer.confirmed == peer.remote_ack == FRAMES
        assert peer.stats["peak_unacked"] <= WINDOW and peer.stats["peak_speculation"] <= WINDOW
        assert len(peer.records) == FRAMES // WINDOW
    # This oracle runs only after both peers finish. No reference data crosses UDP.
    reference = Reference()
    inputs = [random.Random(1500 + p) for p in range(2)]
    prior = 0
    for frame in range(1, FRAMES + 1):
        reference.step(*(r.randrange(4) for r in inputs))
        if frame % WINDOW == 0:
            for peer in peers:
                reg, ram, pixels, pcm, events = peer.records[frame // WINDOW - 1]
                assert (reg, ram, pixels, pcm, events) == (
                    reference.regs, reference.ram, reference.raster(), reference.pcm[prior:], len(reference.pcm) // 128)
                stats["checkpoints"] += 1
                stats["ram_words"] += len(ram)
                stats["pixels"] += len(pixels)
                stats["pcm_samples"] += len(pcm)
            prior = len(reference.pcm)
    assert stats["dropped"] and sum(p.stats["corrections"] for p in peers) > 0
    assert sum(p.stats["stall_ticks"] for p in peers) > 0
    results = {"relay": dict(stats), "peers": [dict(p.stats) for p in peers],
               "trace_ms": [p.trace for p in peers]}
    print("PASS", json.dumps(results, sort_keys=True), flush=True)
    if path := os.environ.get("RESULTS_JSON"):
        Path(path).write_text(json.dumps(results, indent=2) + "\n")


if __name__ == "__main__":
    run(sys.argv[1])
