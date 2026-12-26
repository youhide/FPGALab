#!/usr/bin/env python3
"""Two live simulated consoles with independently owned input streams.
A deterministic logical-round relay exercises actual UDP loopback sockets.
No state, video or audio is transmitted by the input protocol.
"""
import collections
import json
import os
import random
import shlex
import socket
import struct
import subprocess
import sys
from pathlib import Path

PACKET = struct.Struct("!4sIBIB")
WINDOW = 4
FRAMES = 24
ROM = (0x6800, 0x1c00, 0x3e00, 0x3d00, 0x2c00, 0x4001, 0x4403, 0x9000,
       0x1c00, 0x5d00, 0x2c00, 0x4001, 0x4401, 0x6800, 0x7810, 0x4407, 0x9000, 0x8000)
MASK = (1 << 32) - 1


class Reference:
    def __init__(self):
        self.ram = [i * 0x9e3779b9 & MASK for i in range(4096)]
        self.r = [0] * 4
        self.pc = self.timer = self.flags = self.frame = 0
        self.pcm = []

    def step(self, first, second):
        for _ in range(31):
            ins = ROM[self.pc]
            op, d, s, imm = ins >> 12, ins >> 10 & 3, ins >> 8 & 3, ins & 255
            addr = (self.r[s] + imm) & 4095
            self.pc += 1
            self.timer += 1
            value = None
            if op == 1:
                value = self.ram[addr]
            elif op == 2:
                self.ram[addr] = self.r[d]
            elif op == 3:
                value = self.r[d] + self.r[s]
            elif op == 4:
                value = self.r[d] + imm
            elif op == 5:
                value = self.r[d] ^ self.r[s]
            elif op == 6:
                value = first | second << 2
            elif op == 7:
                if self.r[d]:
                    self.pc = imm
            elif op == 8:
                self.pc = imm
            elif op == 9:
                for kind, active in enumerate((self.r[2] != 0, self.r[3] & 1)):
                    if active:
                        for i in range(128):
                            sample = (4096 - 32 * i) * (-1 if i // (8 if kind else 4) % 2 else 1)
                            self.pcm.append((self.frame, kind, i, sample))
                self.frame += 1
                return
            else:
                raise AssertionError("unknown opcode")
            if value is not None:
                self.r[d] = value & MASK
                self.flags = int(self.r[d] == 0)
        raise AssertionError("no yield")

    @property
    def regs(self):
        return sum(word << (32 * i) for i, word in enumerate(
            [self.frame, self.pc, *self.r, self.timer, self.flags]))

    def raster(self):
        sx, sy = 16 + (self.r[3] & 127), 32 + (self.r[1] & 63)
        a, b = self.timer & 127, self.r[3] & 127
        result = []
        for y in range(120):
            for x in range(160):
                p = int(x % 16 == 0 or y % 16 == 0)
                if x in (0, 159) or y in (0, 25, 101, 119):
                    p = 5
                if 5 <= y < 12 and 10 <= x < 10 + a:
                    p = 2
                if 15 <= y < 22 and 10 <= x < 10 + b:
                    p = 3
                if abs(x - sx) <= 4 and abs(y - sy) <= 4:
                    p = 2
                if abs(x - sx) <= 1 and abs(y - sy) <= 1:
                    p = 4
                result.append(p)
        return bytes(result)


class Peer:
    def __init__(self, ident, binary, session, metrics):
        self.ident, self.session, self.metrics = ident, session, metrics
        self.socket = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.socket.bind(("127.0.0.1", 0))
        self.socket.settimeout(2)
        self.local, self.remote, self.used = {}, {}, {}
        self.start, self.head = 0, 0
        self.prediction = 0
        self.process = subprocess.Popen(
            [os.environ.get("VVP", "vvp"), *shlex.split(os.environ.get("VVP_FLAGS", "")), binary],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
        assert self.read() == ["READY"]

    def read(self):
        line = self.process.stdout.readline()
        if not line or line.startswith("FATAL"):
            raise AssertionError(f"RTL failed: {line} ({self.process.poll()})")
        return line.split()

    def send(self, command):
        self.process.stdin.write(command + "\n")
        self.process.stdin.flush()
        return self.read()

    def host(self, op, a=0, b=0, frame=0, player=0, value=0, reject=0):
        result = self.send(f"H {op} {a} {b} {frame} {player} {value} {reject}")
        assert result[0] == "OK"
        return int(result[1], 16)

    def advance(self, own):
        f = self.head
        assert f - self.start < WINDOW
        self.local[f] = own
        remote = self.remote.get(f, self.prediction)
        self.used[f] = remote
        a, b = (own, remote) if self.ident == 0 else (remote, own)
        self.head += 1
        return self.host(1, a, b)

    def packet(self, frame):
        return PACKET.pack(b"FC14", self.session, self.ident, frame, self.local[frame])

    def consume(self, data, address, expected_address):
        if len(data) != PACKET.size or address != expected_address:
            return "invalid"
        magic, session, sender, frame, value = PACKET.unpack(data)
        if (magic != b"FC14" or session != self.session or sender != 1 - self.ident
                or value > 3 or not self.start <= frame < self.head):
            return "invalid"
        if frame in self.remote:
            return "duplicate" if self.remote[frame] == value else "conflict"
        self.remote[frame] = value
        if self.used[frame] != value:
            self.host(2, frame=frame, player=sender, value=value)
            self.used[frame] = value
            self.metrics["corrections"] += 1
            self.metrics["replayed_frames"] += self.head - frame
        return "accepted"

    def state(self):
        parts = self.send("S")
        assert parts[0] == "STATE" and len(parts) == 4102
        return int(parts[1], 16), *map(int, parts[2:6]), [int(x, 16) for x in parts[6:]]

    def barrier(self, reference, prior_samples):
        regs, memory_frame, confirmed, events, allowed, ram = self.state()
        assert (regs, memory_frame, confirmed, events, allowed, ram) == (
            reference.regs, self.head, self.start, prior_samples // 128, 0, reference.ram)
        self.metrics["register_checks"] += 1
        self.metrics["ram_words"] += len(ram)
        for f in range(self.start, self.head):
            assert self.remote[f] == self.used[f]
            assert self.send(f"C {f}") == ["OK", str(f + 1)]
        result = self.send("P")
        assert result[:2] == ["RASTER", str(self.head)]
        raster = bytes(int(x, 16) for x in result[2])
        assert raster == reference.raster()
        self.metrics["pixels"] += len(raster)
        result = self.read()
        assert result[0] == "PCM"
        samples = [tuple(map(int, x.split(","))) for x in result[2:]]
        assert int(result[1]) == len(samples) and samples == reference.pcm[prior_samples:]
        self.metrics["pcm_samples"] += len(samples)
        self.metrics["barriers"] += 1
        self.prediction = self.remote[self.head - 1]
        self.start = self.head
        self.local.clear()
        self.remote.clear()
        self.used.clear()
        return raster

    def close(self):
        try:
            if self.process.poll() is None:
                assert self.send("Q") == ["BYE"]
                assert self.process.wait(timeout=2) == 0
        finally:
            if self.process.poll() is None:
                self.process.kill()
                self.process.wait()
            self.socket.close()


def trial(binary, seed):
    rng = random.Random(seed)
    inputs = [random.Random(seed * 37 + p) for p in range(2)]
    metrics = collections.Counter()
    peers = [Peer(p, binary, seed, metrics) for p in range(2)]
    reference = Reference()
    pending = []
    tick = 0
    capture = None

    def deliver(sender, receiver, payload):
        sender.socket.sendto(payload, receiver.socket.getsockname())
        data, address = receiver.socket.recvfrom(128)
        return receiver.consume(data, address, sender.socket.getsockname())

    def round_trip():
        nonlocal tick, pending
        tick += 1
        for peer in peers:
            for f in peer.local:
                metrics["attempted"] += 1
                if rng.randrange(5) == 0:
                    metrics["dropped"] += 1
                    continue
                delay = rng.randrange(4)
                metrics["delayed"] += int(delay > 0)
                pending.append((tick + delay, peer.ident, peer.packet(f)))
                if rng.randrange(6) == 0:
                    pending.append((tick + delay + 1, peer.ident, peer.packet(f)))
                    metrics["duplicated"] += 1
        due = [item for item in pending if item[0] <= tick]
        pending = [item for item in pending if item[0] > tick]
        rng.shuffle(due)
        for _, p, payload in due:
            result = deliver(peers[p], peers[1 - p], payload)
            metrics["delivered"] += 1
            assert result in ("accepted", "duplicate", "invalid")
            metrics[result] += 1

    try:
        for base in range(0, FRAMES, WINDOW):
            prior_samples = len(reference.pcm)
            for _ in range(WINDOW):
                pair = [generator.randrange(4) for generator in inputs]
                regs = [peer.advance(pair[p]) for p, peer in enumerate(peers)]
                metrics["prediction_divergences"] += int(regs[0] != regs[1])
                reference.step(*pair)
                round_trip()
            for peer in peers:
                peer.host(1, reject=1)
                metrics["window_rejects"] += 1
            for _ in range(24):
                if all(len(peer.remote) == WINDOW for peer in peers):
                    break
                round_trip()
            else:
                raise AssertionError("bounded retry failed")
            # Exercise conflicts and wrong-session messages over real UDP.
            p, q = peers
            original = p.local[base]
            wrong = PACKET.pack(b"FC14", seed, 0, base, original ^ 1)
            assert deliver(p, q, wrong) == "conflict"
            metrics["conflicts_rejected"] += 1
            wrong_session = PACKET.pack(b"FC14", seed + 1, 0, base, original)
            assert deliver(p, q, wrong_session) == "invalid"
            metrics["bad_sessions_rejected"] += 1
            for peer in peers:
                capture = peer.barrier(reference, prior_samples)
            # A delayed stale packet must not retroactively change confirmed output.
            stale = PACKET.pack(b"FC14", seed, 0, base, original ^ 1)
            assert deliver(p, q, stale) == "invalid"
            metrics["stale_rejected"] += 1
        assert metrics["corrections"] and metrics["dropped"] and metrics["prediction_divergences"]
        assert metrics["barriers"] == FRAMES // WINDOW * 2
        metrics["pending_at_end"] = len(pending)
        assert metrics["attempted"] - metrics["dropped"] + metrics["duplicated"] == metrics["delivered"] + len(pending)
        return dict(metrics), capture
    finally:
        for peer in peers:
            peer.close()


def main():
    all_results = []
    for seed in (14, 41):
        results, capture = trial(sys.argv[1], seed)
        all_results.append({"seed": seed, **results})
        print("PASS", json.dumps(all_results[-1], sort_keys=True), flush=True)
    if path := os.environ.get("RESULTS_JSON"):
        Path(path).write_text(json.dumps(all_results, indent=2) + "\n")
    if path := os.environ.get("CAPTURE_PATH"):
        palette = [(11, 22, 37), (20, 41, 65), (132, 241, 255),
                   (251, 183, 123), (240, 247, 252), (83, 109, 133)]
        Path(path).write_bytes(b"P6\n160 120\n255\n" + bytes(c for p in capture for c in palette[p]))


if __name__ == "__main__":
    main()
