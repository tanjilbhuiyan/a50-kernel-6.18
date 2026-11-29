#!/usr/bin/env python3
"""Build M11.2 M5: M4 + the cp-main-offset fix (branch a50-m11-m5-test; driver + DT) with the I8 runtime (I7 + device policy
with a read+mknod radio exception; tools/m11/make_i8_runtime.py). One variable vs M3: CONFIG_INITRAMFS_SOURCE ->
src/m11/i8-runtime/initramfs.list.

Earlier (M3): the M2s kernel and DT with the I7 runtime (ADR-0011 modem EFS RAM copy).

Earlier (M2): the M1 build plus the Shannon modem interface (modem_v1: SEC_SIPC_MODEM_IF, SEC_MODEM_SS310AP and
the symbols it selects; UART_SWITCH off). Branch a50-m11-m2-test = a50-m11-m1-test + the WIP modem_v1 commits.

Earlier (M1): the C6 build (C4 kernel + I6 runtime) plus the modem mailbox and shared memory (MCU_IPC, SHM_IPC).

Branch a50-m11-m1-test = a50-m10-m104c4-test + the M11 WIP mcu_ipc/shm_ipc import, port, DT and defconfig commits.

Earlier (C6): the C4 kernel (build_m104c4.py, branch a50-m10-m104c4-test) with the I6 runtime initramfs.

One variable vs C4: CONFIG_INITRAMFS_SOURCE points at src/m10/i6-runtime/initramfs.list (I5 without the ADR-0005
PulseAudio overlay hook; tools/m10/make_i6_runtime.py). Kernel config otherwise identical; build_a1 checks the config
uses that list and that the cpio differs from M9E2 (A50_RUNTIME_LIST opt-in).
Usage: python3 tools/m11/build_m112m5.py m112m3
"""
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "m10"))
os.environ.setdefault("A50_KERNEL", "src/m10/a2-kernel")
os.environ.setdefault("A50_BRANCH", "a50-m11-m5-test")
LIST = "src/m11/i8-runtime/initramfs.list"
os.environ["A50_RUNTIME_LIST"] = LIST
subprocess.run([sys.executable, "-I", str(ROOT / "tools/m11/make_i8_runtime.py")], check=True)
import build_a1  # noqa: E402

build_a1.AUDIO.update({
    "CONFIG_SND_SOC_SAMSUNG_EXYNOS9610_A50": "y",
    "CONFIG_SND_DYNAMIC_MINORS": "y",
    "CONFIG_SND_SOC_TFA9872": "y",
    "CONFIG_SEC_SND_SYNCHRONIZED_IPC": "y",
    "CONFIG_I2C_EXYNOS5": "y",
    "CONFIG_HIGH_RES_TIMERS": "y",
    "CONFIG_TICK_ONESHOT": "y",
    "CONFIG_SCHED_HRTICK": "y",
    "CONFIG_COMPAT_32BIT_TIME": "y",
    "CONFIG_MCU_IPC": "y",
    "CONFIG_SHM_IPC": "y",
    "CONFIG_SEC_SIPC_MODEM_IF": "y",
    "CONFIG_SEC_MODEM_SS310AP": "y",
    # selected by SEC_MODEM_SS310AP (stock 4.14 config has the same set)
    "CONFIG_UMTS_MODEM_SS310AP": "y",
    "CONFIG_LINK_DEVICE_SHMEM": "y",
    "CONFIG_CP_SECURE_BOOT": "y",
    "CONFIG_LINK_DEVICE_NAPI": "y",
    "CONFIG_MODEM_IF_NET_GRO": "y",
    "CONFIG_MODEM_IF_QOS": "y",
    "CONFIG_CP_ETDAC_OTP_WA": "y",
    "CONFIG_UART_SWITCH": "n",
    "CONFIG_INITRAMFS_SOURCE": '"%s"' % (ROOT / LIST),
})
build_a1.main()
