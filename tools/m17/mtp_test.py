#!/usr/bin/env python3
"""Test of the MTP gadget function (f_mtp) in the emulator with dummy_hcd: the phone side through /dev/mtp_usb and the
computer side through usbfs run on the same kernel. Not for the phone. Prints one PASS or FAIL line per step."""
import ctypes
import errno
import fcntl
import glob
import os
import struct
import threading
import time

G = "/sys/kernel/config/usb_gadget/g1"
IN, OUT, EV = 0x81, 0x02, 0x83          # corrected from the descriptors below
SEND_FILE, RECEIVE_FILE, SEND_EVENT, SEND_HDR = 0x40204D00, 0x40204D01, 0x40104D03, 0x40204D04
bad = 0


def w(path, text):
    with open(path, "w") as f:
        f.write(text)


def check(name, ok, info=""):
    global bad
    bad += not ok
    print("MTP", "PASS" if ok else "FAIL", name, info, flush=True)


def err(fn, *a):
    try:
        return fn(*a)
    except OSError as e:
        return -e.errno


def bg(fn, *a):
    out = []
    t = threading.Thread(target=lambda: out.append(err(fn, *a)), daemon=True)
    t.start()

    def result(limit=10):
        t.join(limit)
        return out[0] if out else "HANG"
    return result


class Host:
    def __init__(self):
        global IN, OUT, EV
        for _ in range(50):
            for d in glob.glob("/sys/bus/usb/devices/*/idProduct"):
                if err(lambda p: open(p).read().strip(), d) == "0afe":
                    self.d = os.path.dirname(d)
                    break
            else:
                time.sleep(.1)
                continue
            break
        num = [int(open(f"{self.d}/{x}").read()) for x in ("busnum", "devnum")]
        for _ in range(50):
            if os.path.isdir(glob.escape(self.d) + "/" + os.path.basename(self.d) + ":1.0"):
                break
            time.sleep(.1)
        self.name = open(glob.glob(f"{self.d}/*:1.0/interface")[0]).read().strip()
        self.speed = open(f"{self.d}/speed").read().strip()
        for e in glob.glob(f"{self.d}/*:1.0/ep_*"):
            a = int(open(e + "/bEndpointAddress").read(), 16)
            if open(e + "/type").read().strip() == "Interrupt":
                EV = a
            elif a & 0x80:
                IN = a
            else:
                OUT = a
        self.fd = os.open("/dev/bus/usb/%03d/%03d" % tuple(num), os.O_RDWR)
        fcntl.ioctl(self.fd, 0x8004550F, struct.pack("I", 0))

    def xfer(self, ep, data, ms=4000):
        """bulk or interrupt transfer; returns the bytes read or the count written"""
        size = data if isinstance(data, int) else len(data)
        b = ctypes.create_string_buffer(size or 1) if isinstance(data, int) else ctypes.create_string_buffer(data, max(size, 1))
        arg = struct.pack("IIIxxxxQ", ep, size, ms, ctypes.addressof(b))
        libc = ctypes.CDLL(None, use_errno=True)
        n = libc.ioctl(self.fd, ctypes.c_ulong(0xC0185502), arg)
        if n < 0:
            raise OSError(ctypes.get_errno(), "usbfs")
        return b.raw[:n] if ep & 0x80 else n

    def ctrl(self, typ, req, length, data=b""):
        b = ctypes.create_string_buffer(data, length)
        libc = ctypes.CDLL(None, use_errno=True)
        n = libc.ioctl(self.fd, ctypes.c_ulong(0xC0185500), struct.pack("BBHHHIxxxxQ", typ, req, 0, 0, length, 2000, ctypes.addressof(b)))
        if n < 0:
            raise OSError(ctypes.get_errno(), "usbfs")
        return b.raw[:n]

    def read_all(self):
        """one transfer: until a short read"""
        out = b""
        while True:
            d = self.xfer(IN, 16384)
            out += d
            if len(d) < 16384:
                return out

    def send_all(self, data, zlp=True):
        for i in range(0, len(data), 16384):
            self.xfer(OUT, data[i:i + 16384])
        if zlp and len(data) % 512 == 0:
            self.xfer(OUT, b"")

    def close(self):
        os.close(self.fd)


def rng(fd, length, cmd=0, tid=0):
    return struct.pack("iqqHI", fd, 0, length, cmd, tid)


if os.path.ismount("/sys/kernel/config") is False:
    os.system("mount -t configfs none /sys/kernel/config")
os.makedirs(G + "/strings/0x409"); os.makedirs(G + "/configs/c.1/strings/0x409")
w(G + "/idVendor", "0x1209"); w(G + "/idProduct", "0x0afe")
os.mkdir(G + "/functions/mtp.mtp")
time.sleep(.5)
check("device node", os.path.exists("/dev/mtp_usb"))
check("second instance refused", err(os.mkdir, G + "/functions/mtp.two") == -errno.EBUSY)
os.symlink(G + "/functions/mtp.mtp", G + "/configs/c.1/f1")
dev = os.open("/dev/mtp_usb", os.O_RDWR)
check("second open refused", err(os.open, "/dev/mtp_usb", os.O_RDWR) == -errno.EBUSY)
check("write while offline", err(os.write, dev, b"x") == -errno.ENODEV)
r = bg(os.read, dev, 16384)             # as the server does: waits for the cable
udc = os.listdir("/sys/class/udc")[0]
w(G + "/UDC", udc)
h = Host()
check("enumeration", h.name == "MTP", f"name={h.name} speed={h.speed}")
cmd = struct.pack("<IHHI", 12, 1, 0x1001, 1)
h.xfer(OUT, cmd); check("command", r() == cmd)

for size in (0, 12, 511, 512, 513, 16384, 65536, 200000):
    d = os.urandom(size); r = bg(h.read_all); n = err(os.write, dev, d)
    check(f"answer of {size}", n == size and r() == d)

blob = os.urandom(5_000_000); open("/tmp/f", "wb").write(blob)
for size in (0, 1, 500, 4084, 65524, 65536, 5_000_000):
    f = os.open("/tmp/f", os.O_RDONLY); r = bg(h.read_all)
    t = time.time(); ret = err(fcntl.ioctl, dev, SEND_HDR, rng(f, size, 0x1009, 7)); got = r(30); t = time.time() - t
    want = struct.pack("<IHHI", size + 12, 2, 0x1009, 7) + blob[:size]
    check(f"file to computer, {size}", isinstance(ret, (int, bytes)) and got == want, f"{size / t / 1e6:.0f} MB/s" if size > 4e6 else "")
    os.close(f)
f = os.open("/tmp/f", os.O_RDONLY)
r = bg(h.read_all); err(fcntl.ioctl, dev, SEND_FILE, rng(f, 1000)); check("file without header", r() == blob[:1000])
r = bg(h.read_all); check("file shorter than announced", err(fcntl.ioctl, dev, SEND_FILE, rng(f, 100 + len(blob))) == -errno.EIO)
os.write(dev, b"end"); r(20)
check("file not open for writing", err(fcntl.ioctl, dev, RECEIVE_FILE, rng(f, 10)) == -errno.EBADF)
os.close(f)

for size, ann in ((1, 1), (512, 512), (65536, 65536), (1048576, 1048576), (3_000_001, 3_000_001), (700_000, 0xFFFFFFFF), (131072, 0xFFFFFFFF)):
    f = os.open("/tmp/g", os.O_RDWR | os.O_CREAT | os.O_TRUNC); r = bg(h.send_all, blob[:size])
    ret = err(fcntl.ioctl, dev, RECEIVE_FILE, rng(f, ann)); q = bg(os.read, dev, 16384); r(20); h.xfer(OUT, cmd)
    check(f"file from computer, {size}{' unknown length' if ann != size else ''}",
          isinstance(ret, (int, bytes)) and open("/tmp/g", "rb").read() == blob[:size] and q() == cmd)
    os.close(f)

ev = ctypes.create_string_buffer(b"event-123456", 12); r = bg(h.xfer, EV, 28)
fcntl.ioctl(dev, SEND_EVENT, struct.pack("QQ", 12, ctypes.addressof(ev))); check("event", r() == b"event-123456")

check("status idle", h.ctrl(0xA1, 0x67, 4) == struct.pack("<HH", 4, 0x2001))
f = os.open("/tmp/f", os.O_RDONLY); s = bg(fcntl.ioctl, dev, SEND_HDR, rng(f, len(blob), 0x1009, 8)); h.xfer(IN, 16384)
h.ctrl(0x21, 0x64, 6, struct.pack("<HI", 0x4001, 8))
check("cancel ends the transfer", s() == -errno.ECANCELED)
check("status busy after cancel", h.ctrl(0xA1, 0x67, 4) == struct.pack("<HH", 4, 0x2019))
check("reply to the canceled command dropped", err(os.write, dev, b"reply") == -errno.ECANCELED)
check("status idle again", h.ctrl(0xA1, 0x67, 4) == struct.pack("<HH", 4, 0x2001))
while isinstance(err(h.xfer, IN, 16384, 300), bytes):
    pass
r = bg(h.read_all); os.write(dev, b"next"); check("transfer after cancel", r() == b"next")
r = bg(os.read, dev, 16384); time.sleep(.2); h.ctrl(0x21, 0x64, 6, struct.pack("<HI", 0x4001, 9)); check("cancel ends a read", r() == -errno.ECANCELED)
check("cancel reported once more", err(os.read, dev, 16384) == -errno.ECANCELED)

for i in range(5):
    r = bg(os.read, dev, 16384); time.sleep(.1); h.close(); w(G + "/UDC", "\n"); got = r(); time.sleep(.3)
    if i == 0:
        check("cable out ends a read", isinstance(got, int) and got < 0, str(got))
    w(G + "/UDC", udc); h = Host()
r = bg(os.read, dev, 16384); h.xfer(OUT, cmd); got = r(3)
check("works after five reconnects", got == cmd, str(got)[:60])

f = os.open("/tmp/f", os.O_RDONLY); s = bg(fcntl.ioctl, dev, SEND_FILE, rng(f, len(blob))); h.xfer(IN, 16384); h.close(); w(G + "/UDC", "\n")
got = s(); check("cable out ends a file transfer", isinstance(got, int) and got < 0, str(got))
os.unlink(G + "/configs/c.1/f1"); os.rmdir(G + "/functions/mtp.mtp")
check("function removed while open", not os.path.exists("/dev/mtp_usb") and err(os.write, dev, b"x") == -errno.ENODEV)
os.close(dev)
os.mkdir(G + "/functions/mtp.mtp"); time.sleep(.3); check("created again", os.path.exists("/dev/mtp_usb"))
print("MTP result:", "FAIL" if bad else "PASS", f"({bad} failed)")
