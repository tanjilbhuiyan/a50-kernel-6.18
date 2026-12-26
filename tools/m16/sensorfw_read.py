#!/usr/bin/env python3
"""Read a sensorfwd sensor the way Qt does, on the phone as root:  python3 - SENSOR SECONDS < sensorfw_read.py
SENSOR: accelerometersensor | orientationsensor | alssensor. Prints samples (changes only for orientation)."""
import os, socket, struct, sys, time, dbus
name, secs = sys.argv[1], float(sys.argv[2])
fmt, iface = {"accelerometersensor": ("<Qfff4x", "local.AccelerometerSensor"), "orientationsensor": ("<QI4x", "local.OrientationSensor"),
              "alssensor": ("<QI4x", "local.ALSSensor")}[name]
bus = dbus.SystemBus(); S = "com.nokia.SensorService"
m = dbus.Interface(bus.get_object(S, "/SensorManager", introspect=False), "local.SensorManager")
print("loadPlugin", bool(m.loadPlugin(name, signature="s")))
sid = int(m.requestSensor(name, dbus.Int64(os.getpid()), signature="sx")); print("session", sid)
k = socket.socket(socket.AF_UNIX); k.connect("/run/sensord.sock"); k.sendall(struct.pack("<i", sid)); k.settimeout(0.5)
s = dbus.Interface(bus.get_object(S, "/SensorManager/" + name, introspect=False), iface)
time.sleep(0.3); s.setInterval(sid, 200, signature="ii"); s.start(sid, signature="i")
try:
    print("valid", bool(s.isValid()), "| description:", s.description(), "| error:", s.errorString() or "-")
    end = time.time() + secs; raw = b""; got = 0; last = None; shown = 0; first = True
    while time.time() < end:
        try:
            d = k.recv(4096)
        except socket.timeout:
            continue
        if not d:
            print("socket closed"); break
        if first and d[:1] in (b"\n", b"\x0a"): d = d[1:]      # handshake byte
        first = False; raw += d; z = struct.calcsize(fmt)
        while len(raw) >= 4:
            n = struct.unpack_from("<I", raw)[0]
            if n > 1000:
                print("unexpected data", raw[:32].hex()); raw = b""; break
            if len(raw) < 4 + n * z: break
            for i in range(n):
                v = struct.unpack_from(fmt, raw, 4 + i * z); got += 1
                if v[1:] != last and shown < int(os.environ.get("MAX", 40)) and (name != "accelerometersensor" or got % 5 == 1):
                    print(f"t={time.time() - end + secs:.1f} {v[1:]}", flush=True); shown += 1
                last = v[1:]
            raw = raw[4 + n * z:]
    print("samples", got, "last", last)
finally:
    s.stop(sid, signature="i"); m.releaseSensor(name, sid, dbus.Int64(os.getpid()), signature="six")
