#!/usr/bin/env python3
"""Light level from sensorfwd against screen brightness, on the phone as root:  python3 - SECONDS < brightness_log.py
One line per second in which the brightness or the light level (by more than 20 %) changes, and every 30 s."""
import os, socket, struct, sys, time, dbus
S = "com.nokia.SensorService"; name = "alssensor"; bus = dbus.SystemBus()
m = dbus.Interface(bus.get_object(S, "/SensorManager", introspect=False), "local.SensorManager")
m.loadPlugin(name, signature="s"); sid = int(m.requestSensor(name, dbus.Int64(os.getpid()), signature="sx"))
k = socket.socket(socket.AF_UNIX); k.connect("/run/sensord.sock"); k.sendall(struct.pack("<i", sid)); k.settimeout(0.2)
s = dbus.Interface(bus.get_object(S, "/SensorManager/" + name, introspect=False), "local.ALSSensor")
time.sleep(0.3); s.start(sid, signature="i")
end = time.time() + float(sys.argv[1]); raw = b""; first = True; lux = []; shown = (None, -1); tick = time.time(); beat = 0
print("BRIGHT_START", time.strftime("%T"), flush=True)
try:
    while time.time() < end:
        try:
            d = k.recv(4096)
            if first and d[:1] == b"\n": d = d[1:]
            first = False; raw += d
        except socket.timeout:
            pass
        while len(raw) >= 4:
            n = struct.unpack_from("<I", raw)[0]
            if len(raw) < 4 + 16 * n: break
            lux += [struct.unpack_from("<QI", raw, 4 + 16 * i)[1] for i in range(n)]; raw = raw[4 + 16 * n:]
        if time.time() - tick < 1: continue
        tick = time.time(); b = int(open("/sys/class/backlight/panel/brightness").read())
        last = lux[-1] if lux else shown[1]
        if b != shown[0] or abs(last - shown[1]) > max(2, 0.2 * shown[1]) or tick - beat >= 30:
            print(time.strftime("%T"), f"lux={last} range={min(lux, default=last)}-{max(lux, default=last)} backlight={b}", flush=True)
            shown = (b, last); beat = tick
        lux = lux[-1:]
finally:
    s.stop(sid, signature="i"); m.releaseSensor(name, sid, dbus.Int64(os.getpid()), signature="six")
    print("BRIGHT_DONE", time.strftime("%T"), flush=True)
