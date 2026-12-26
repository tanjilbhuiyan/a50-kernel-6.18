#!/usr/bin/env python3
"""M17.1: which programs open /dev/video* (fanotify, needs root). Watches until uptime SECONDS (argument), changes nothing.
The Android container has its own device files; it waits for them and watches both."""
import ctypes
import glob
import os
import select
import struct
import sys
import time

libc = ctypes.CDLL(None, use_errno=True)


def up():
    return float(open("/proc/uptime").read().split()[0])


def container():
    """/dev/video* of the container, seen through one of its processes."""
    for pid in filter(str.isdigit, os.listdir("/proc")):
        try:
            if open(f"/proc/{pid}/cmdline").read().startswith(("/vendor/bin/", "/system/bin/")):
                found = glob.glob(f"/proc/{pid}/root/dev/video*")
                if found:
                    return found
        except OSError:
            pass
    return []


devices = container()
while not devices and up() < float(sys.argv[1]):
    time.sleep(0.1)
    devices = container()
groups = {}
for dev in glob.glob("/dev/video*") + devices:
    # FAN_NONBLOCK | FAN_REPORT_FID: events carry no open file, so watching does not open the device itself
    fan = libc.fanotify_init(0x2 | 0x200, os.O_RDONLY)
    if fan < 0:
        raise SystemExit("fanotify_init: " + os.strerror(ctypes.get_errno()))
    if libc.fanotify_mark(fan, 1, ctypes.c_uint64(0x20), -100, dev.encode()) < 0:  # FAN_MARK_ADD, FAN_OPEN
        raise SystemExit("fanotify_mark: " + os.strerror(ctypes.get_errno()))
    groups[fan] = dev


def info(pid):
    try:
        cmd = open(f"/proc/{pid}/cmdline").read().replace("\0", " ")[:110]
        rest = open(f"/proc/{pid}/stat").read().rsplit(")", 1)[1].split()
        return cmd, rest[1]
    except OSError:
        return "(gone)", "0"


print("watching", " ".join(groups.values()), "from", up(), flush=True)
count = {}
while up() < float(sys.argv[1]):
    for fan in select.select(list(groups), [], [], 0.5)[0]:
        data = os.read(fan, 4096)
        while len(data) >= 24:
            size, _, _, _, _, _, pid = struct.unpack_from("<IBBHQii", data)
            data = data[size:]
            cmd, ppid = info(pid)
            key = (cmd, groups[fan])
            count[key] = count.get(key, 0) + 1
            if count[key] == 1:
                print(up(), "pid", pid, groups[fan], cmd, "| parent", info(ppid)[0], flush=True)
for (cmd, target), n in count.items():
    print(n, "x", target, cmd)
print("done")
