#!/usr/bin/env python3
"""Log the SM5713 USB-C (CC) state on 6.18, one line per change. Read-only. usage: cc_log.py [seconds]

Bus i2c_0 (13830000) address 0x33; registers from the 4.14 sm5713_typec.h. The interrupt registers (0x01..) are
not read. CC_STATUS bits 2:0: 1 = partner is a source (phone is sink), 2 = partner is a sink (phone is source).
"""
import fcntl, glob, os, sys, time, ctypes
REGS = {"STATUS1": 0x0B, "STATUS2": 0x0C, "STATUS3": 0x0D, "CC_STATUS": 0x28, "CC_CNTL1": 0x29, "CC_CNTL2": 0x2A,
        "CC_CNTL3": 0x2B, "PD_CNTL1": 0x38, "PD_CNTL2": 0x39}
ROLE = {0: "none", 1: "phone=sink", 2: "phone=SOURCE", 3: "audio", 4: "audio+charge", 5: "debug"}
bus = next(os.path.basename(p) for p in glob.glob("/sys/bus/i2c/devices/i2c-*")
           if os.path.realpath(p + "/of_node").endswith("i2c@13830000"))
fd = os.open("/dev/" + bus, os.O_RDWR)
fcntl.ioctl(fd, 0x0706, 0x33)  # I2C_SLAVE_FORCE: from rvm on sm5713-typec owns the chip; reads only


class Smbus(ctypes.Structure):
    _fields_ = [("rw", ctypes.c_uint8), ("cmd", ctypes.c_uint8), ("size", ctypes.c_uint32), ("data", ctypes.c_void_p)]


def rd(reg):
    buf = (ctypes.c_uint8 * 34)()
    fcntl.ioctl(fd, 0x0720, Smbus(1, reg, 2, ctypes.addressof(buf)))  # I2C_SMBUS, read byte data
    return buf[0]


def up():
    return float(open("/proc/uptime").read().split()[0])


def udc():
    return open(glob.glob("/sys/class/udc/*/state")[0]).read().strip()


end = up() + float(sys.argv[1]) if len(sys.argv) > 1 else 0
last = None
while True:
    try:
        v = {n: rd(r) for n, r in REGS.items()}
        s = v["CC_STATUS"]
        key = " ".join(f"{n}={x:02x}" for n, x in v.items()) + f" | {ROLE.get(s & 7, '?')} flip={s >> 5 & 1} udc={udc()}"
    except OSError as e:
        key = f"read error {e}"
    if key != last:
        print(f"{time.strftime('%T')} up={up():.1f} {key}", flush=True)
        last = key
    if up() >= end:
        break
    time.sleep(0.3)
