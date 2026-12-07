#!/bin/sh
# M14.1 m141b (read-only) on the validated M13.5 interim image (m141b = m135i BOOT/DT). No ACPM request.
# Reads the CPUCL0/CPUCL1/MIF/G3D PLL and CPU mux/div registers and probes APM SRAM page by page (each /dev/mem read
# in its own process, so a bus fault costs one read), then parses the ACPM plugin table and the DVFS fvmap.
# Text: /var/log/m13/m141b.txt (collected by chain.sh). SRAM image: /var/log/m14/m141b-apm-sram.bin (private).
set -u
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
out=/var/log/m13/m141b.txt; mkdir -p /var/log/m13 /var/log/m14; : > "$out"
log() { printf '%s\n' "$*" | tee -a "$out"; sync; }
up() { cut -d. -f1 /proc/uptime; }
while [ "$(up)" -lt 90 ]; do sleep 2; done
log "M141B_START uptime=$(up) kernel=$(uname -r)"
cat > /run/m141b_probe.py <<'PYEOF'
#!/usr/bin/env python3
"""M14.1 m141b (read-only, runs on the phone under 6.18): DVFS PLL rates and the ACPM fvmap tables.

Every /dev/mem access runs in its own child process, so a bus fault (SIGBUS) costs only that read; the parent
records which accesses failed. Only 32-bit reads. No write anywhere except the output files.

PLLs (stock cal-if/exynos9610/cmucal-sfr.c, cmucal-node.c): PLL_CON0 fields P [13:8], M [25:16], S [2:0],
MUX_SEL bit 4, STABLE bit 29, ENABLE bit 31; rate = 26 MHz * M / (P * 2^S) (matches stock's PLL_RATE_MPS tables).
APM SRAM (stock DT acpm_ipc: 0x02039000 + 0x15000): ACPM framework at initdata 0x6F00 (plugins offset, count),
48-byte plugin entries (id, base_addr, acpm_ops, plugin_ops, secure/extern masks, timer{period,mult}, is_attached,
size, stay_attached, fw_name), DVFS plugin = fw_name containing "DVFS"; fvmap at (base_addr & ~1) + 0x6000
(stock acpm.c:155-168), 24-byte fvmap_header per domain (fvmap.h), rate/volt pairs at o_ratevolt.

Usage: python3 -I m141b_probe.py OUT_TEXT_APPEND OUT_SRAM_BIN
"""
import os
import struct
import subprocess
import sys

OSC = 26_000_000
SRAM_BASE, SRAM_SIZE, PAGE = 0x2039000, 0x15000, 0x1000
INITDATA, FVMAP_OFFSET = 0x6F00, 0x6000
DOMAINS = ['MIF', 'INT', 'CPUCL0', 'CPUCL1', 'G3D', 'INTCAM', 'CAM', 'DISP', 'AUD', 'CP']   # ACPM_DVFS ids 0..9
REGS = [  # name, physical address, gate (None = always read)
    ('CPUCL0 PLL_CON0', 0x10900000 + 0x0140, None),
    ('CPUCL0 SWITCH_USER PLL_CON0', 0x10900000 + 0x0120, None),
    ('CPUCL0 MUX_CLK_CPUCL0_PLL', 0x10900000 + 0x1000, None),
    ('CPUCL0 DIV_CLK_CPUCL0_CPU', 0x10900000 + 0x1810, None),
    ('CPUCL1 PLL_CON0', 0x10800000 + 0x0120, None),
    ('CPUCL1 SWITCH_USER PLL_CON0', 0x10800000 + 0x0100, None),
    ('CPUCL1 MUX_CLK_CPUCL1_PLL', 0x10800000 + 0x1000, None),
    ('CPUCL1 DIV_CLK_CPUCL1_CPU', 0x10800000 + 0x1810, None),
    ('MIF PLL_CON0', 0x10400000 + 0x0120, None),
    ('G3D PLL_CON0', 0x11430000 + 0x0120, 'gpu'),
    ('G3D SWITCH_USER PLL_CON0', 0x11430000 + 0x0100, 'gpu'),
]
CHILD = r'''
import mmap, os, sys
addr, size = int(sys.argv[1], 0), int(sys.argv[2], 0)
base = addr & ~0xfff
fd = os.open('/dev/mem', os.O_RDONLY | os.O_SYNC)
m = mmap.mmap(fd, (addr - base) + size, mmap.MAP_SHARED, mmap.PROT_READ, offset=base)
out = bytearray()
for off in range(addr - base, addr - base + size, 4):
    out += m[off:off + 4]
sys.stdout.buffer.write(bytes(out))
'''


def read(addr, size):
    """Read size bytes at a physical address in a child process; None if the child dies (bus fault)."""
    r = subprocess.run([sys.executable, '-I', '-c', CHILD, hex(addr), hex(size)], capture_output=True, timeout=20)
    if r.returncode != 0 or len(r.stdout) != size:
        return None, r.returncode
    return r.stdout, 0


def u32(b, off):
    return struct.unpack_from('<I', b, off)[0]


def pll_rate(v):
    p, m, s = (v >> 8) & 0x3f, (v >> 16) & 0x3ff, v & 0x7
    return (OSC * m // (p << s)) if p else 0, p, m, s


def main():
    text, sram_out = sys.argv[1], sys.argv[2]
    lines = []
    say = lines.append
    gpu = os.path.exists('/sys/devices/platform/11500000.mali/driver')
    say('M141B_GPU_BOUND %s' % gpu)
    for name, addr, gate in REGS:
        if gate == 'gpu' and not gpu:
            say('M141B_REG %-30s %#010x skipped (GPU not bound)' % (name, addr))
            continue
        b, rc = read(addr, 4)
        if b is None:
            say('M141B_REG %-30s %#010x FAULT rc=%d' % (name, addr, rc))
            continue
        v = u32(b, 0)
        extra = ''
        if name.endswith(' PLL_CON0') and 'SWITCH' not in name:
            rate, p, m, s = pll_rate(v)
            extra = ' P=%d M=%d S=%d mux_sel=%d stable=%d enable=%d rate=%d Hz' % (
                p, m, s, (v >> 4) & 1, (v >> 29) & 1, (v >> 31) & 1, rate)
        say('M141B_REG %-30s %#010x = %#010x%s' % (name, addr, v, extra))

    image = bytearray(SRAM_SIZE)
    bad = []
    for off in range(0, SRAM_SIZE, PAGE):
        b, rc = read(SRAM_BASE + off, PAGE)
        if b is None:
            bad.append(off)
        else:
            image[off:off + PAGE] = b
    say('M141B_SRAM pages=%d readable=%d faulted=%s' % (
        SRAM_SIZE // PAGE, SRAM_SIZE // PAGE - len(bad), ' '.join('%#x' % o for o in bad) or 'none'))
    with open(sram_out, 'wb') as f:
        f.write(image)

    def ok(off, n):
        return all(not (bo <= o < bo + PAGE) for o in (off, off + n - 1) for bo in bad) and off + n <= SRAM_SIZE

    if not ok(INITDATA, 8):
        say('M141B_FVMAP initdata page not readable')
    else:
        plugins, nplug = u32(image, INITDATA), u32(image, INITDATA + 4)
        say('M141B_PLUGINS offset=%#x count=%d' % (plugins, nplug))
        dvfs = None
        for i in range(min(nplug, 32)):
            e = plugins + 48 * i
            if not ok(e, 48):
                say('M141B_PLUGIN %d entry not readable' % i)
                continue
            pid, base, att, size, stay, fwn = (u32(image, e), u32(image, e + 4), image[e + 32],
                                               u32(image, e + 36), image[e + 40], u32(image, e + 44))
            name = ''
            if fwn and ok(fwn, 1):
                name = bytes(image[fwn:fwn + 32]).split(b'\0')[0].decode('ascii', 'replace')
            say('M141B_PLUGIN %d id=%d base=%#x attached=%d stay=%d size=%#x name=%r' % (i, pid, base, att, stay, size, name))
            if att == 1 and stay == 1 and 'dvfs' in name.lower():
                dvfs = base & ~1
        if dvfs is None:
            say('M141B_FVMAP no attached DVFS plugin found')
        else:
            fv = dvfs + FVMAP_OFFSET
            say('M141B_FVMAP base=%#x (sram+%#x)' % (SRAM_BASE + fv, fv))
            for i, dom in enumerate(DOMAINS):
                h = fv + 24 * i
                if not ok(h, 24):
                    say('M141B_FV %s header not readable' % dom)
                    continue
                dtype, nlv, nmem = image[h], image[h + 1], image[h + 2]
                init_lv = image[h + 8]
                o_rv = struct.unpack_from('<H', image, h + 20)[0]
                levels = []
                for j in range(nlv):
                    o = fv + o_rv + 8 * j
                    if not ok(o, 8):
                        levels.append('?')
                        break
                    levels.append('%d:%d' % (u32(image, o), u32(image, o + 4)))
                say('M141B_FV %-6s type=%d levels=%d members=%d init_lv=%d kHz:uV %s' % (
                    dom, dtype, nlv, nmem, init_lv, ' '.join(levels)))
    with open(text, 'a') as f:
        f.write('\n'.join(lines) + '\n')
    print('\n'.join(lines))


if __name__ == '__main__':
    main()
PYEOF
python3 -I /run/m141b_probe.py "$out" /var/log/m14/m141b-apm-sram.bin
log "M141B_PROBE rc=$?"
sync
log "M141B_SYSTEM online=$(cat /sys/devices/system/cpu/online) state=$(systemctl is-system-running) failed=$(systemctl show -p NFailedUnits --value)"
log "M141B_DONE uptime=$(up)"
