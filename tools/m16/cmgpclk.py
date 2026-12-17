# Read-only: CMU_CMGP I2C/USI01 mux + divider registers (offsets from the vendor cmucal-sfr.c, exynos9610)
import mmap, os, struct
fd = os.open("/dev/mem", os.O_RDONLY | os.O_SYNC)
m = mmap.mmap(fd, 0x2000, mmap.MAP_SHARED, mmap.PROT_READ, offset=0x11c00000)
for name, off in (("MUX_CLK_CMGP_I2C", 0x1004), ("MUX_CLK_CMGP_USI01", 0x100c), ("DIV_CLK_CMGP_I2C", 0x1804)):
    print("%-20s +%04x = %08x" % (name, off, struct.unpack_from("<I", m, off)[0]))
