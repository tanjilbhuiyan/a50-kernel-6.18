import mmap, os, struct
fd = os.open("/dev/mem", os.O_RDONLY | os.O_SYNC)
m = mmap.mmap(fd, 0x1000, mmap.MAP_SHARED, mmap.PROT_READ, offset=0x11c20000)
names = ["gpm%d" % i for i in range(26)]
for i, n in enumerate(names):
    o = i * 0x20
    con, dat, pud, drv = struct.unpack_from("<4I", m, o)
    print("%-6s +%03x CON=%08x DAT=%08x PUD=%08x DRV=%08x" % (n, o, con, dat, pud, drv))
