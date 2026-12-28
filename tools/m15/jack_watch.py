#!/usr/bin/env python3
"""On the phone, as root: print the headset jack's state and its events for N seconds (default 40). Reads only."""
import fcntl, glob, os, select, struct, sys, time
SW = {2: "headphones", 4: "microphone"}
KEY = {226: "middle button", 582: "voice button", 115: "volume up", 114: "volume down"}
EV = struct.Struct("llHHi")
path = next((f"/dev/input/{os.path.basename(os.path.dirname(os.path.dirname(p)))}" for p in glob.glob("/sys/class/input/event*/device/name")
             if "Headset Jack" in open(p).read()), None)
if not path:
    sys.exit("JACK no input device")
fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK)
buf = bytearray(8)
fcntl.ioctl(fd, (2 << 30) | (len(buf) << 16) | (ord("E") << 8) | 0x1B, buf)  # EVIOCGSW
state = int.from_bytes(buf, "little")
print("JACK", path, "now:", ", ".join(n for b, n in SW.items() if state >> b & 1) or "nothing plugged", flush=True)
start = time.monotonic()
end = start + int(sys.argv[1] if len(sys.argv) > 1 else 40)
while (left := end - time.monotonic()) > 0:
    if not select.select([fd], [], [], left)[0]:
        break
    data = os.read(fd, EV.size * 64)
    for i in range(0, len(data), EV.size):
        _, _, typ, code, val = EV.unpack_from(data, i)
        if typ == 5 and code in SW:
            print(f"{time.monotonic() - start:5.1f} s  {SW[code]} {'in' if val else 'out'}", flush=True)
        elif typ == 1:
            print(f"{time.monotonic() - start:5.1f} s  {KEY.get(code, code)} {'pressed' if val else 'released'}", flush=True)
print("JACK end")
