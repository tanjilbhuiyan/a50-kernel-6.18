#!/usr/bin/env python3
"""Build M14.2 m142e (m142a stack + ACPM FVP plugin built in and attached, DVFS byte-length fix): the M12 integration tree plus the read-only SM5713 battery driver.

Branch a50-m124-bat-test (worktree src/m12/bat-kernel) = the M12.6 stack + the M12.4 charger control + a
**backlight device** in a50-decon (DCS 0x51, stock EA8076 table, 0-255), so repowerd's BrightnessControl works.
Dump timer 420 s. Config, runtime (I9), diagnostics and the 900 s dump timer follow the M12.1/M12.3 builds.

Usage: python3 tools/m12/build_m124a.py [TAG]
"""
import json
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TAG = sys.argv[1] if len(sys.argv) > 1 else 'm142e'
SEED_SRC = ROOT / 'src/m94/m9e2-out/.config'
SEED_DIR = ROOT / f'src/m11/{TAG}-seed'
LIST = 'src/m12/i10-runtime/initramfs.list'
MASK = ' systemd.mask=bluebinder.service'
POWER_MASKS = ('a50-enable-autosuspend.service', 'sleep.target')

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'm10'))
os.environ.setdefault('A50_KERNEL', 'src/m14/cpufreq-kernel')
os.environ.setdefault('A50_BRANCH', 'a50-m14-cpufreq')
os.environ['A50_RUNTIME_LIST'] = LIST
subprocess.run([sys.executable, '-I', str(ROOT / 'tools/m12/make_i10_runtime.py')], check=True)

# Seed: the phone-tested M9E2 configuration with the command-line bluebinder mask removed (nothing else).
assert not SEED_DIR.exists(), 'Choose a fresh tag; refusing overwrite'
seed_text = SEED_SRC.read_text()
head = re.search(r'^CONFIG_CMDLINE="([^"]*)"$', seed_text, re.M)
assert head, 'M9E2 seed has no CONFIG_CMDLINE'
cmdline = head.group(1)
assert cmdline.count(MASK) == 1, cmdline
cmdline = cmdline.replace(MASK, '')
# M12.6: repowerd unmasked (blanking through repowerd); sleep.target and autosuspend stay masked until M12.7.
assert 'systemd.mask=repowerd.service' in cmdline
cmdline = cmdline.replace(' systemd.mask=repowerd.service', '')
assert 'repowerd' not in cmdline
# ADR-0013 D: the framebuffer console (`console=tty0`) turned a fault storm into a 44 s stall. Keep the fast
# bootloader-provided console=ram and the 4 MiB ring buffer; evidence comes from last_kmsg and dmesg.
assert 'console=tty0 ' in cmdline + ' ', cmdline
cmdline = cmdline.replace('console=tty0 ', '')
masks = re.findall(r'systemd\.mask=(\S+)', cmdline)
assert tuple(masks) == POWER_MASKS, masks
assert 'bluebinder' not in cmdline
assert 'console=tty0' not in cmdline and 'loglevel=7' in cmdline and 'ignore_loglevel' in cmdline
SEED_DIR.mkdir(parents=True)
(SEED_DIR / '.config').write_text(seed_text.replace(head.group(0), 'CONFIG_CMDLINE="%s"' % cmdline))

import build_a1  # noqa: E402

build_a1.SEED = SEED_DIR / '.config'
build_a1.AUDIO.update({
    'CONFIG_SND_SOC_SAMSUNG_ABOX_VSS': 'y',  # M11.3 S3: voice call path
    'CONFIG_A50_DIAG_DUMP_AFTER': '900',   # as the M13.5 interim (m135i)
    'CONFIG_SND_SOC_SAMSUNG_EXYNOS9610_A50': 'y',
    'CONFIG_SND_DYNAMIC_MINORS': 'y',
    'CONFIG_SND_SOC_TFA9872': 'y',
    'CONFIG_SEC_SND_SYNCHRONIZED_IPC': 'y',
    'CONFIG_I2C_EXYNOS5': 'y',
    'CONFIG_CPU_IDLE': 'y',  # M12.7a: Samsung cpupm + exynos64 cpuidle (downstream port)
    'CONFIG_EXYNOS_CPUPM': 'y',
    'CONFIG_ARM64_EXYNOS_CPUIDLE': 'n',   # M13.5: mainline cpuidle-psci route
    'CONFIG_ARM_PSCI_CPUIDLE': 'y',
    'CONFIG_ARM_PSCI_CPUIDLE_DOMAIN': 'y',   # selected
    'CONFIG_DT_IDLE_GENPD': 'y',            # selected
    'CONFIG_CPU_IDLE_MULTIPLE_DRIVERS': 'y',  # selected by the exynos64 driver
    'CONFIG_CPU_IDLE_GOV_MENU': 'y',
    'CONFIG_CPU_IDLE_GOV_LADDER': 'y',       # default
    'CONFIG_DT_IDLE_STATES': 'y',            # selected by the exynos64 driver
    'CONFIG_HIGH_RES_TIMERS': 'y',
    'CONFIG_HZ_PERIODIC': 'n',   # M13.5 step 10: tickless idle as stock (NO_HZ_IDLE) and gki_defconfig (NO_HZ)
    'CONFIG_NO_HZ_IDLE': 'y',
    'CONFIG_NO_HZ': 'y',
    'CONFIG_NO_HZ_COMMON': 'y',
    'CONFIG_NTP_PPS': 'n',      # depends on !NO_HZ_COMMON; no PPS source on the phone
    'CONFIG_PM_DEBUG': 'n',     # as the M13.5 interim (m135i)
    'CONFIG_PM_SLEEP_DEBUG': 'n',
    # M14.2: ACPM DVFS clocks + generic cpufreq-dt; userspace governor so nothing changes a rate on its own
    'CONFIG_EXYNOS_ACPM_CLK': 'y',
    # M14.2: the ACPM FVP plugin, built in as stock does (stock firmware/Makefile fw-external, FIRMWARE_IN_KERNEL)
    'CONFIG_EXTRA_FIRMWARE': '"exynos9610_acpm_fvp.fw"',
    'CONFIG_EXTRA_FIRMWARE_DIR': '"%s"' % (ROOT / 'src/m14/acpm-firmware'),
    'CONFIG_CPU_FREQ': 'y',
    'CONFIG_CPU_FREQ_STAT': 'y',
    'CONFIG_CPU_FREQ_DEFAULT_GOV_USERSPACE': 'y',
    'CONFIG_CPU_FREQ_GOV_USERSPACE': 'y',
    'CONFIG_CPUFREQ_DT': 'y',
    'CONFIG_CPUFREQ_DT_PLATDEV': 'y',
    'CONFIG_TICK_ONESHOT': 'y',
    'CONFIG_SCHED_HRTICK': 'y',
    'CONFIG_COMPAT_32BIT_TIME': 'y',
    'CONFIG_MCU_IPC': 'y',
    'CONFIG_SHM_IPC': 'y',
    'CONFIG_SEC_SIPC_MODEM_IF': 'y',
    'CONFIG_SEC_MODEM_SS310AP': 'y',
    # selected by SEC_MODEM_SS310AP (stock 4.14 config has the same set)
    'CONFIG_UMTS_MODEM_SS310AP': 'y',
    'CONFIG_LINK_DEVICE_SHMEM': 'y',
    'CONFIG_CP_SECURE_BOOT': 'y',
    'CONFIG_LINK_DEVICE_NAPI': 'y',
    'CONFIG_MODEM_IF_NET_GRO': 'y',
    'CONFIG_MODEM_IF_QOS': 'y',
    'CONFIG_CP_ETDAC_OTP_WA': 'y',
    'CONFIG_UART_SWITCH': 'n',
    'CONFIG_BATTERY_SM5713': 'y',  # M12.4 read-only SM5713 battery reporting
    'CONFIG_BACKLIGHT_CLASS_DEVICE': 'y',
    'CONFIG_INITRAMFS_SOURCE': '"%s"' % (ROOT / LIST),
})
build_a1.main()

# Verify the built configuration rather than the seed only.
OUT = ROOT / f'src/m10/{TAG}-out'
built = (OUT / '.config').read_text()
built_head = re.search(r'^CONFIG_CMDLINE="([^"]*)"$', built, re.M)
assert built_head, 'built config has no CONFIG_CMDLINE'
assert built_head.group(1) == cmdline, built_head.group(1)
assert 'bluebinder' not in built_head.group(1)
assert 'console=tty0' not in built_head.group(1) and 'loglevel=7' in built_head.group(1)
assert tuple(re.findall(r'systemd\.mask=(\S+)', built_head.group(1))) == POWER_MASKS
init = (ROOT / 'src/m11/i9-runtime/halium-init-runtime').read_text()
initlist = (ROOT / 'src/m11/i9-runtime/initramfs.list').read_text()
assert 'run/systemd/system/bluebinder.service' in init
assert 'file /init %s ' % (ROOT / 'src/m11/i9-runtime/halium-init-runtime') in initlist
assert 'file /a50/m64/prepare_policy.sh %s ' % (ROOT / 'src/m11/i8-runtime/payload/prepare_policy.sh') in initlist
assert (ROOT / 'reference/m11-modem/i9-init-delta.patch').is_file()

# Move the build record next to the other M11 evidence and add the S7-specific checks.
record = ROOT / f'reference/m10-audio/{TAG}-build-results.json'
result = json.loads(record.read_text())
record.unlink()
result['built_in_cmdline'] = cmdline
result['bluebinder_disable'] = {
    'built_in_cmdline_mask': False,
    'runtime_mask': '/run/systemd/system/bluebinder.service -> /dev/null',
    'runtime_init': 'src/m11/i9-runtime/halium-init-runtime',
}
(ROOT / 'reference/m12-power').mkdir(parents=True, exist_ok=True)
(ROOT / f'reference/m12-power/{TAG}-build-results.json').write_text(json.dumps(result, indent=2) + '\n')
print(json.dumps({'files': result['files'], 'built_in_cmdline': cmdline}, indent=2))
