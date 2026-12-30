#!/usr/bin/env python3
"""rdboxdb vs redis-server vs redis in a container, for a disposable test server. Run: python3 bench/bench.py"""
import csv, io, shutil, socket, statistics, subprocess, time
from pathlib import Path

RD = str(Path(__file__).parent.parent / "bin" / "rdboxdb")
IMAGE = "redis:7-alpine"


class Server:
    def __init__(self, kind, port):
        self.kind, self.port, self.name = kind, port, f"rdbench-{port}"
        start = time.perf_counter()
        if kind == "docker":
            subprocess.run(["docker", "run", "-d", "--rm", "--name", self.name, "-p", f"{port}:6379", IMAGE], check=True, capture_output=True)
            self.proc = None
        else:
            args = [RD, "serve", "--port", str(port)] if kind == "rdboxdb" else ["redis-server", "--port", str(port), "--save", "", "--appendonly", "no"]
            self.proc = subprocess.Popen(args, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        while True:
            try:
                if self.send(b"PING\r\n").startswith(b"+PONG"):
                    break
            except OSError:
                pass
            if time.perf_counter() - start > 30:
                raise SystemExit(f"{kind} did not answer on {port}")
            time.sleep(0.0005)
        self.ready_ms = (time.perf_counter() - start) * 1000

    def send(self, data, replies=1):
        with socket.create_connection(("127.0.0.1", self.port), 2) as s:
            s.sendall(data)
            out = b""
            while out.count(b"\r\n") < replies:
                chunk = s.recv(65536)
                if not chunk:
                    break
                out += chunk
        return out

    def mb(self):
        if self.proc:
            return int(subprocess.check_output(["ps", "-o", "rss=", "-p", str(self.proc.pid)])) / 1024
        used = subprocess.check_output(["docker", "stats", "--no-stream", "--format", "{{.MemUsage}}", self.name], text=True).split()[0]
        for unit, scale in (("GiB", 1024), ("MiB", 1), ("KiB", 1 / 1024)):
            if used.endswith(unit):
                return float(used[: -len(unit)]) * scale
        raise ValueError(used)

    def stop(self):
        if self.proc:
            self.proc.terminate()
            self.proc.wait()
        else:
            subprocess.run(["docker", "rm", "-f", self.name], check=True, capture_output=True)


def throughput(port, pipeline):
    n = 1_000_000 if pipeline > 1 else 100_000
    out = subprocess.check_output(["redis-benchmark", "-p", str(port), "-n", str(n), "-P", str(pipeline), "-r", "100000", "-t", "set,get,incr,lpush", "--csv"], text=True)
    return {r["test"]: float(r["rps"]) for r in csv.DictReader(io.StringIO(out))}


def measure(kind, base):
    starts = []
    for i in range(7):
        s = Server(kind, base + i)
        starts.append(s.ready_ms)
        s.stop()
    r = {"ready ms": statistics.median(starts)}
    s = Server(kind, base)
    try:
        time.sleep(1)
        r["idle MB"] = s.mb()
        s.send(b"".join(b"SET key:%d value:%d\r\n" % (i, i) for i in range(10_000)), 10_000)
        r["10k keys MB"] = s.mb()
        for p in (1, 16):
            runs = [throughput(s.port, p) for _ in range(3)]
            r.update({f"{op} P{p} k/s": statistics.median(x[op] for x in runs) / 1000 for op in runs[0]})
    finally:
        s.stop()
    ten = []
    try:
        start = time.perf_counter()
        for i in range(10):
            ten.append(Server(kind, base + 20 + i))
        r["10 servers ready ms"] = (time.perf_counter() - start) * 1000
        time.sleep(1)
        r["10 servers MB"] = sum(s.mb() for s in ten)
    finally:
        for s in ten:
            s.stop()
    return r


if __name__ == "__main__":
    kinds = ["rdboxdb", "redis-server"]
    if shutil.which("docker") and subprocess.run(["docker", "image", "inspect", IMAGE], capture_output=True).returncode == 0:
        kinds.append("docker")
    res = {k: measure(k, 17100 + 100 * i) for i, k in enumerate(kinds)}
    print("| metric | " + " | ".join(kinds) + " |\n|---" * 1 + "|---" * len(kinds) + "|")
    for m in res["rdboxdb"]:
        print(f"| {m} | " + " | ".join(f"{res[k][m]:,.1f}" for k in kinds) + " |")
