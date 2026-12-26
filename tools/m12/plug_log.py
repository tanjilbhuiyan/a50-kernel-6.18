#!/usr/bin/env python3
"""Log charger plug events on 6.18: VBUS, status and uevents, one line per change. Read-only.
usage: plug_log.py SECONDS > FILE   (run detached: USB SSH drops at the unplug)

"uevent" lines are what user space (upower, the icon) gets; "chip" lines are the state polled every 0.1 s.
"""
import re, select, socket, sys, time
P = "/sys/class/power_supply/"
def rd(n):
    try: return open(P + n).read().strip()
    except OSError as e: return f"err{e.errno}"
def irq():
    for l in open("/proc/interrupts"):
        if re.search(r"\bsm5713$", l.strip()): return sum(int(x) for x in l.split()[1:9])
    return -1
s = socket.socket(socket.AF_NETLINK, socket.SOCK_DGRAM, 15); s.setsockopt(1, 33, 4 << 20); s.bind((0, 1)); s.setblocking(False)  # SO_RCVBUFFORCE
end, last = time.monotonic() + float(sys.argv[1]), None
def out(k, m): print(f"{time.monotonic():9.2f} {k:6} {m} irq={irq()}", flush=True)
while time.monotonic() < end:
    if select.select([s], [], [], 0.1)[0]:
        try: raw = s.recv(65536)
        except OSError as e: out("lost", f"uevents dropped, errno {e.errno}"); continue
        f = dict(x.split("=", 1) for x in raw.decode(errors="replace").split("\0") if "=" in x)
        if f.get("SUBSYSTEM") == "power_supply" and f.get("POWER_SUPPLY_NAME") in ("battery", "ac", "usb"):
            out("uevent", f'{f["POWER_SUPPLY_NAME"]} {f.get("POWER_SUPPLY_STATUS", "")} online={f.get("POWER_SUPPLY_ONLINE", "-")}')
    now = (rd("battery/status"), "ac=" + rd("ac/online"), "usb=" + rd("usb/online"))
    if now != last: out("chip", " ".join(now)); last = now
print("PLUG_LOG_DONE irq=%d" % irq())
