#!/usr/bin/env python3
"""Build M10.4 C6: the C4 kernel (build_m104c4.py, branch a50-m10-m104c4-test) with the I6 runtime initramfs.

One variable vs C4: CONFIG_INITRAMFS_SOURCE points at src/m10/i6-runtime/initramfs.list (I5 without the ADR-0005
PulseAudio overlay hook; tools/m10/make_i6_runtime.py). Kernel config otherwise identical; build_a1 checks the config
uses that list and that the cpio differs from M9E2 (A50_RUNTIME_LIST opt-in).
Usage: A50_BRANCH=a50-m10-m104c4-test python3 tools/m10/build_m104c6.py m104c6
"""
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).resolve().parent))
os.environ.setdefault("A50_KERNEL", "src/m10/a2-kernel")
os.environ.setdefault("A50_BRANCH", "a50-m10-m104c4-test")
LIST = "src/m10/i6-runtime/initramfs.list"
os.environ["A50_RUNTIME_LIST"] = LIST
subprocess.run([sys.executable, "-I", str(ROOT / "tools/m10/make_i6_runtime.py")], check=True)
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
    "CONFIG_INITRAMFS_SOURCE": '"%s"' % (ROOT / LIST),
})
build_a1.main()
