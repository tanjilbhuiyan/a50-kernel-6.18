#!/usr/bin/env python3
"""Convert an Intel HEX firmware file (stock 4.14 firmware/*.fw.ihex) to a flat binary.

Data (00) and end (01) records are used; start-address records (03, 05: entry point, no data) are ignored; the data must be contiguous. The output starts at the
lowest address (the ACPM plugin loader places it at the plugin's SRAM base itself).
Usage: python3 -I ihex2bin.py IN.ihex OUT.bin
"""
import sys

data = {}
for n, line in enumerate(open(sys.argv[1]), 1):
    line = line.strip()
    if not line:
        continue
    assert line.startswith(':'), n
    b = bytes.fromhex(line[1:])
    cnt, addr, typ = b[0], (b[1] << 8) | b[2], b[3]
    assert (sum(b) & 0xff) == 0, 'checksum line %d' % n
    if typ == 1:
        break
    if typ in (3, 5):
        continue                      # entry point only
    assert typ == 0, 'unsupported record type %d on line %d' % (typ, n)
    for i in range(cnt):
        data[addr + i] = b[4 + i]
lo, hi = min(data), max(data) + 1
assert len(data) == hi - lo, 'non-contiguous data'
open(sys.argv[2], 'wb').write(bytes(data[a] for a in range(lo, hi)))
print('%s: %d bytes from %#x' % (sys.argv[2], hi - lo, lo))
