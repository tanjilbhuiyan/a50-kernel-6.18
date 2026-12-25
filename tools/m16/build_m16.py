#!/usr/bin/env python3
"""Build the M16 sensor hub / GNSS image (a50-m16-sensors branch, seeded from the M15 m15v build)."""

import json
import os
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]


def configure(build_a1, letter):
    """Config deltas of the m16<letter> line (also used by tools/review/build_rv.py)."""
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
    if letter >= "e":
        # m16e on: build in the CHUB bootloader + A50 hub OS like stock 4.14 (firmware/Makefile fw-external); the dir is
        # made by tools/m16/make_firmware.sh and also carries the M14.2 ACPM FVP plugin (one EXTRA_FIRMWARE_DIR).
        fw = ROOT / "src/m16/firmware"
        names = ["exynos9610_acpm_fvp.fw", "sensorhub/shub_bl.fw", "sensorhub/shub_exynos9610_a50.fw"]
        assert all((fw / n).is_file() for n in names), "run tools/m16/make_firmware.sh first"
        build_a1.AUDIO["CONFIG_EXTRA_FIRMWARE"] = '"%s"' % " ".join(names)
        build_a1.AUDIO["CONFIG_EXTRA_FIRMWARE_DIR"] = '"%s"' % fw
    if letter >= "i":
        # m16i on: the stock per-chip factory ops (raw_data, calibration); exynos9610-a50_core_defconfig values.
        for chip in ("ACCELOMETER_ICM42605M", "GYROSCOPE_ICM42605M", "MAGNETIC_AK09918C", "PROXIMITY_STK3X3X",
                     "LIGHT_TCS3701"):
            build_a1.AUDIO["CONFIG_SENSORS_SSP_" + chip] = "y"
    if letter >= "j":
        build_a1.AUDIO["CONFIG_USI_V2"] = "y"  # m16j on: CMGP USI mode switches for the hub's sensor ports (stock overlay)
    if letter == "h" or letter >= "k":
        build_a1.AUDIO["CONFIG_I2C_ALGOBIT"] = "y"  # selected by I2C_GPIO
        build_a1.AUDIO["CONFIG_I2C_GPIO"] = "y"  # m16h on: grip sensor (tc3xxk) on its bit-banged bus, as stock i2c@20


if __name__ == "__main__":
    TAG = sys.argv[1] if len(sys.argv) > 1 else "m16a"
    if not (TAG.startswith("m16") and len(TAG) == 4 and TAG[3].isalpha()):
        raise SystemExit("usage: build_m16.py m16<TAG letter>")
    os.environ["A50_KERNEL"] = "src/m14/gpu-ondemand-kernel"
    os.environ["A50_BRANCH"] = "a50-m16-sensors"
    os.environ.pop("A50_RUNTIME_LIST", None)
    sys.path.insert(0, str(ROOT / "tools/m10"))
    import build_a1
    configure(build_a1, TAG[3])
    build_a1.OUT = ROOT / f"src/m10/{TAG}-out"
    build_a1.main()
    results = json.loads((ROOT / f"reference/m10-audio/{TAG}-build-results.json").read_text())
    (ROOT / f"reference/m12-power/{TAG}-build-results.json").write_text(json.dumps(results, indent=2) + "\n")
