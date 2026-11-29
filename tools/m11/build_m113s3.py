#!/usr/bin/env python3
"""Build M11.3 S3: S2 + the ABOX voice call (VSS) path (branch a50-m11-s3-test; CONFIG_SND_SOC_SAMSUNG_ABOX_VSS=y,
abox vss DT child). Earlier S2: S1 + the melfas_mip4 DT event-format fallback fix. Earlier S1: the M11.2 M5 build with only the diagnostic dump timer
CONFIG_A50_DIAG_DUMP_AFTER raised 420 -> 900 s, so the owner has time for the call and SMS before the timed dump.
Usage: python3 tools/m11/build_m113s3.py m113s3
"""
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "m10"))
os.environ.setdefault("A50_KERNEL", "src/m10/a2-kernel")
os.environ.setdefault("A50_BRANCH", "a50-m11-s3-test")
LIST = "src/m11/i8-runtime/initramfs.list"
os.environ["A50_RUNTIME_LIST"] = LIST
subprocess.run([sys.executable, "-I", str(ROOT / "tools/m11/make_i8_runtime.py")], check=True)
import build_a1  # noqa: E402

build_a1.AUDIO.update({
    "CONFIG_SND_SOC_SAMSUNG_ABOX_VSS": "y",  # M11.3 S3: voice call path
    "CONFIG_A50_DIAG_DUMP_AFTER": "900",  # M11.3 S1: diagnostic dump timer only (M5: 420)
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
