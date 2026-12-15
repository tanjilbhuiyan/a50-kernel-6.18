#!/usr/bin/env python3
"""Build the M16 sensor hub / GNSS image (a50-m16-sensors branch, seeded from the M15 m15v build)."""

import json
import os
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
TAG = sys.argv[1] if len(sys.argv) > 1 else "m16a"
if not (TAG.startswith("m16") and len(TAG) == 4 and TAG[3].isalpha()):
    raise SystemExit("usage: build_m16.py m16<TAG letter>")

os.environ["A50_KERNEL"] = "src/m14/gpu-ondemand-kernel"
os.environ["A50_BRANCH"] = "a50-m16-sensors"
os.environ.pop("A50_RUNTIME_LIST", None)
sys.path.insert(0, str(ROOT / "tools/m10"))
import build_a1

seed = ROOT / "src/m10/m15v-out"
build_a1.SEED = seed / ".config"
build_a1.SEED_CPIO = seed / "usr/initramfs_data.cpio"
build_a1.AUDIO = {
    "CONFIG_NANOHUB": "y",
    "CONFIG_NANOHUB_MAILBOX": "y",
    "CONFIG_SENSORS_SSP": "y",
    "CONFIG_SENSORS_SSP_A50": "y",
    "CONFIG_SENSORS_SSP_GYROFILE_FOR_MAG": "y",
    "CONFIG_SENSORS_TC3XXK": "y",
    "CONFIG_SENSORS_SSP_ACCELOMETER": "y",
    "CONFIG_SENSORS_SSP_GYROSCOPE": "y",
    "CONFIG_SENSORS_SSP_MAGNETIC": "y",
    "CONFIG_SENSORS_SSP_PROXIMITY": "y",
    "CONFIG_SENSORS_SSP_LIGHT": "y",
    "CONFIG_IIO": "y",
    "CONFIG_IIO_BUFFER": "y",
    "CONFIG_IIO_KFIFO_BUF": "y",
}
build_a1.OUT = ROOT / f"src/m10/{TAG}-out"
build_a1.main()
results = json.loads((ROOT / f"reference/m10-audio/{TAG}-build-results.json").read_text())
(ROOT / f"reference/m12-power/{TAG}-build-results.json").write_text(json.dumps(results, indent=2) + "\n")
