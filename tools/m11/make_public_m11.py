#!/usr/bin/env python3
"""Create the M11 public profile configuration: the M10.4 profile config plus the M11 modem/VSS symbols, resolved by
the kernel's own olddefconfig on the clean M11 tree (`src/m11/wip-kernel`, `a50-m11-wip`).

Differences from the phone-tested diagnostic build (`src/m10/m114s7-out/.config`) are deliberate and documented:
no `CONFIG_A50_DIAG_DUMP_AFTER`/test-branch diagnostics (`-a50-diag`), localversion `-a50-m11`, and the M5
`systemd.mask=bluebinder.service` word removed from the built-in command line (M11.4). The public builder validates the
DTB and the I9 cpio against the phone-tested build; the Image is not hash-locked (diagnostics differ).

Writes reproduce/m11-modem/config. Usage: python3 tools/m11/make_public_m11.py
"""
import os
import re
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
M10 = ROOT / 'reproduce/m10-audio/config'
OUT = ROOT / 'reproduce/m11-modem/config'
KERNEL = ROOT / 'src/m11/wip-kernel'
WORK = ROOT / 'src/m11/public-config-build'
DROP_CMDLINE_WORD = ' systemd.mask=bluebinder.service'
# The explicit M11 delta (tools/m11/build_m114s7.py minus the diagnostic dump timer). Derived symbols come from
# olddefconfig on the clean tree.
M11 = {
    'CONFIG_SND_SOC_SAMSUNG_ABOX_VSS': 'y',
    'CONFIG_SND_SOC_SAMSUNG_EXYNOS9610_A50': 'y',
    'CONFIG_SND_DYNAMIC_MINORS': 'y',
    'CONFIG_SND_SOC_TFA9872': 'y',
    'CONFIG_SEC_SND_SYNCHRONIZED_IPC': 'y',
    'CONFIG_I2C_EXYNOS5': 'y',
    'CONFIG_HIGH_RES_TIMERS': 'y',
    'CONFIG_TICK_ONESHOT': 'y',
    'CONFIG_SCHED_HRTICK': 'y',
    'CONFIG_COMPAT_32BIT_TIME': 'y',
    'CONFIG_MCU_IPC': 'y',
    'CONFIG_SHM_IPC': 'y',
    'CONFIG_SEC_SIPC_MODEM_IF': 'y',
    'CONFIG_SEC_MODEM_SS310AP': 'y',
    'CONFIG_UMTS_MODEM_SS310AP': 'y',
    'CONFIG_LINK_DEVICE_SHMEM': 'y',
    'CONFIG_CP_SECURE_BOOT': 'y',
    'CONFIG_LINK_DEVICE_NAPI': 'y',
    'CONFIG_MODEM_IF_NET_GRO': 'y',
    'CONFIG_MODEM_IF_QOS': 'y',
    'CONFIG_CP_ETDAC_OTP_WA': 'y',
    'CONFIG_UART_SWITCH': 'n',
}


def main():
    text = M10.read_text()
    # M11.4: drop the M5 bluebinder word; keep log_buf_len=4M as in the phone-tested M9/M10/M11 images (the larger
    # ring matters when a driver floods it, see risk R13).
    text = re.sub(r'^CONFIG_CMDLINE="([^"]*)"$',
                  lambda m: 'CONFIG_CMDLINE="%s"' % (m.group(1).replace(DROP_CMDLINE_WORD, '')
                                                     .replace('console=tty0 ', '') + ' log_buf_len=4M'),
                  text, flags=re.M)
    text = re.sub(r'^CONFIG_LOCALVERSION=.*$', 'CONFIG_LOCALVERSION="-a50-m11"', text, flags=re.M)
    assert 'bluebinder' not in text.partition('CONFIG_CMDLINE')[2].splitlines()[0]
    # ADR-0013 D: the framebuffer console is not a kernel console any more (console=ram only).
    assert 'console=tty0' not in text.partition('CONFIG_CMDLINE')[2].splitlines()[0]
    text += ''.join(('# %s is not set\n' % k) if v == 'n' else ('%s=%s\n' % (k, v)) for k, v in M11.items())
    text = re.sub(r'^CONFIG_INITRAMFS_SOURCE=.*$', 'CONFIG_INITRAMFS_SOURCE="@INITRAMFS@"', text, flags=re.M)

    if WORK.exists():
        shutil.rmtree(WORK)
    WORK.mkdir(parents=True)
    listing = str(ROOT / 'src/m11/i9-runtime/initramfs.list')
    (WORK / '.config').write_text(text.replace('@INITRAMFS@', listing))
    ack = ROOT / 'src/ack-6.18'
    clang = ack / 'prebuilts/clang/host/linux-x86/clang-r584948c'
    (WORK / 'shim').mkdir()
    (WORK / 'shim/bc').symlink_to(ack / 'prebuilts/build-tools/linux-x86/bin/gavinhoward-bc')
    env = {k: v for k, v in os.environ.items()
           if k not in ('LOCALVERSION', 'KCONFIG_CONFIG', 'KCONFIG_ALLCONFIG', 'KBUILD_OUTPUT',
                        'KCFLAGS', 'KCPPFLAGS', 'KRUSTFLAGS', 'KBUILD_EXTRA_SYMBOLS')}
    env.update(PATH=':'.join(map(str, (WORK / 'shim', clang / 'bin',
                                      ack / 'prebuilts/kernel-build-tools/linux_musl-x86/bin',
                                      ack / 'prebuilts/build-tools/linux-x86/bin'))) + ':' + env['PATH'],
               LIBCLANG_PATH=str(clang / 'lib'))
    subprocess.run(['make', '-C', str(KERNEL), '-j8', 'ARCH=arm64', 'LLVM=1', 'O=%s' % WORK,
                    'RUSTC=%s' % (ack / 'prebuilts/rust-toolchain/linux-x86/1.91.1.p3/bin/rustc'),
                    'BINDGEN=%s' % (ack / 'prebuilts/clang-tools/linux-x86/bin/bindgen'), 'olddefconfig'],
                   check=True, env=env, stdout=subprocess.DEVNULL)
    resolved = (WORK / '.config').read_text().replace(listing, '@INITRAMFS@')
    assert resolved.count('@INITRAMFS@') == 1
    assert 'bluebinder' not in resolved.partition('CONFIG_CMDLINE')[2].splitlines()[0]
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(resolved)
    print('wrote %s (%d lines)' % (OUT.relative_to(ROOT), len(resolved.splitlines())))
    print('M11 symbols:', ' '.join('%s=%s' % (k.replace('CONFIG_', ''), resolved.split('CONFIG_' + k.split('CONFIG_')[1] + '=')[1].splitlines()[0])
                                   for k in ('CONFIG_MCU_IPC', 'CONFIG_SHM_IPC', 'CONFIG_SEC_MODEM_SS310AP',
                                             'CONFIG_SND_SOC_SAMSUNG_ABOX_VSS', 'CONFIG_COMPAT_32BIT_TIME')))
    print('localversion:', re.search(r'^CONFIG_LOCALVERSION="([^"]*)"', resolved, re.M).group(1))
    print('cmdline masks:', sorted(re.findall(r'systemd\.mask=(\S+)', resolved)))


if __name__ == '__main__':
    main()
