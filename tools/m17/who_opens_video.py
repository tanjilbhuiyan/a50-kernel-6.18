#!/usr/bin/env python3
"""M17.1: which programs open /dev/video* after the start. Polls /proc/*/fd until uptime SECONDS (argument), read-only."""
import os
import sys
import time

seen = {}
while float(open("/proc/uptime").read().split()[0]) < float(sys.argv[1]):
    for pid in filter(str.isdigit, os.listdir("/proc")):
        try:
            for fd in os.listdir(f"/proc/{pid}/fd"):
                target = os.readlink(f"/proc/{pid}/fd/{fd}")
                if target.startswith("/dev/video"):
                    cmd = open(f"/proc/{pid}/cmdline").read().replace("\0", " ")[:100]
                    ppid = open(f"/proc/{pid}/stat").read().rsplit(")", 1)[1].split()[1]
                    key = (cmd, target)
                    if key not in seen:
                        print(open("/proc/uptime").read().split()[0], pid, "parent", ppid, target, cmd, flush=True)
                    seen[key] = seen.get(key, 0) + 1
        except OSError:
            pass
print("done", len(seen))
