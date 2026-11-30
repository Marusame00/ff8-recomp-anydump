#!/usr/bin/env python3
"""Query the psxrecomp debug server for per-frame GPU/CPU phase timing.

The runtime binds 127.0.0.1:4380 when built with PSX_DEBUG_TOOLS (build-diag).
frame_perf separates guest emulation time from GL scene time, so a laggy scene
can be attributed to the CPU (interpreter / guest code) or the GPU (draw calls,
fill) instead of guessed at.

Usage: perf_probe.py [cmd ...]   (default: frame_perf)
"""
import json
import socket
import sys

HOST, PORT = "127.0.0.1", 4380


def ask(cmd, timeout=10.0):
    with socket.create_connection((HOST, PORT), timeout=timeout) as s:
        s.settimeout(timeout)
        s.sendall((json.dumps({"cmd": cmd}) + "\n").encode())
        buf = b""
        while not buf.endswith(b"\n"):
            chunk = s.recv(65536)
            if not chunk:
                break
            buf += chunk
    return json.loads(buf.decode("utf-8", "replace").strip())


def main():
    cmds = sys.argv[1:] or ["frame_perf"]
    for cmd in cmds:
        try:
            print(json.dumps(ask(cmd), indent=2, sort_keys=True))
        except Exception as exc:
            print("probe failed for %r: %s" % (cmd, exc))
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
