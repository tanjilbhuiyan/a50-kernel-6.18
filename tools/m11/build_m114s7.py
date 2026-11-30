#!/usr/bin/env python3
"""Build M11.4 S7 (M11 DoD): the M11.3 S3 kernel source (branch a50-m11-s7-test = a50-m11-s3-test, no source change)
with the M5 built-in command-line mask `systemd.mask=bluebinder.service` removed and the I9 runtime (I8 + a runtime
mask for bluebinder.service) instead. Everything else is the S3 build: same defconfig delta (ABOX/VSS/TFA9872,
mcu_ipc/shm_ipc/modem_v1, CONFIG_COMPAT_32BIT_TIME) and the 900 s diagnostic dump timer.

One variable against S3: how bluebinder.service is disabled (built-in command line word -> runtime symlink).
The rild/ofono/a50-audio-route M5 masks are already absent from the built-in command line; this script asserts the
remaining mask set is exactly the three M12 power masks.
Usage: python3 tools/m11/build_m114s7.py [TAG]
"""
import json
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TAG = sys.argv[1] if len(sys.argv) > 1 else 'm114s7'
SEED_SRC = ROOT / 'src/m94/m9e2-out/.config'
SEED_DIR = ROOT / f'src/m11/{TAG}-seed'
LIST = 'src/m11/i9-runtime/initramfs.list'
MASK = ' systemd.mask=bluebinder.service'
POWER_MASKS = ('repowerd.service', 'a50-enable-autosuspend.service', 'sleep.target')

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'm10'))
os.environ.setdefault('A50_KERNEL', 'src/m10/a2-kernel')
os.environ.setdefault('A50_BRANCH', 'a50-m11-s7-test')
os.environ['A50_RUNTIME_LIST'] = LIST
subprocess.run([sys.executable, '-I', str(ROOT / 'tools/m11/make_i9_runtime.py')], check=True)

# Seed: the phone-tested M9E2 configuration with the command-line bluebinder mask removed (nothing else).
assert not SEED_DIR.exists(), 'Choose a fresh tag; refusing overwrite'
seed_text = SEED_SRC.read_text()
head = re.search(r'^CONFIG_CMDLINE="([^"]*)"$', seed_text, re.M)
assert head, 'M9E2 seed has no CONFIG_CMDLINE'
cmdline = head.group(1)
assert cmdline.count(MASK) == 1, cmdline
cmdline = cmdline.replace(MASK, '')
masks = re.findall(r'systemd\.mask=(\S+)', cmdline)
assert tuple(masks) == POWER_MASKS, masks
assert 'bluebinder' not in cmdline
SEED_DIR.mkdir(parents=True)
(SEED_DIR / '.config').write_text(seed_text.replace(head.group(0), 'CONFIG_CMDLINE="%s"' % cmdline))

import build_a1  # noqa: E402

build_a1.SEED = SEED_DIR / '.config'
build_a1.AUDIO.update({
    'CONFIG_SND_SOC_SAMSUNG_ABOX_VSS': 'y',  # M11.3 S3: voice call path
    'CONFIG_A50_DIAG_DUMP_AFTER': '900',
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
    # selected by SEC_MODEM_SS310AP (stock 4.14 config has the same set)
    'CONFIG_UMTS_MODEM_SS310AP': 'y',
    'CONFIG_LINK_DEVICE_SHMEM': 'y',
    'CONFIG_CP_SECURE_BOOT': 'y',
    'CONFIG_LINK_DEVICE_NAPI': 'y',
    'CONFIG_MODEM_IF_NET_GRO': 'y',
    'CONFIG_MODEM_IF_QOS': 'y',
    'CONFIG_CP_ETDAC_OTP_WA': 'y',
    'CONFIG_UART_SWITCH': 'n',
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
(ROOT / 'reference/m11-modem').mkdir(parents=True, exist_ok=True)
(ROOT / f'reference/m11-modem/{TAG}-build-results.json').write_text(json.dumps(result, indent=2) + '\n')
print(json.dumps({'files': result['files'], 'built_in_cmdline': cmdline}, indent=2))
