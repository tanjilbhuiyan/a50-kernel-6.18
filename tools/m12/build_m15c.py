#!/usr/bin/env python3
"""M15.3 microSD bring-up: dwmmc2 host + exynos9610 dw_mmc type + DT node, MMC core enabled."""

import os
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
TAG = sys.argv[1] if len(sys.argv) > 1 else "m15c"
if TAG not in {"m15c", "m15d", "m15e", "m15f", "m15g", "m15h", "m15i", "m15j", "m15k", "m15l", "m15m", "m15n", "m15o"}:
    raise SystemExit("usage: build_m15c.py [m15c|m15d|m15e|m15f|m15g|m15h|m15i|m15j|m15k|m15l|m15m|m15n|m15o]")

os.environ["A50_KERNEL"] = "src/m14/gpu-ondemand-kernel"
os.environ["A50_BRANCH"] = "a50-m15-microsd"
os.environ.pop("A50_RUNTIME_LIST", None)
sys.path.insert(0, str(ROOT / "tools/m10"))
import build_a1

seed = ROOT / "src/m10/m144a-out"
build_a1.SEED = seed / ".config"
build_a1.SEED_CPIO = seed / "usr/initramfs_data.cpio"
build_a1.AUDIO = {
    "CONFIG_MMC": "y",
    "CONFIG_MMC_DW": "y",
    "CONFIG_MMC_DW_EXYNOS": "y",
    "CONFIG_MMC_BLOCK": "y",
    "CONFIG_LEDS_SM5713_TORCH": "y",
    "CONFIG_LEDS_CLASS_FLASH": "y",
}
build_a1.OUT = ROOT / f"src/m10/{TAG}-out"
build_a1.main()
# the runner verifies reference/m12-power/$TAG-build-results.json
import json
results = json.loads((ROOT / f"reference/m10-audio/{TAG}-build-results.json").read_text())
(ROOT / f"reference/m12-power/{TAG}-build-results.json").write_text(json.dumps(results, indent=2) + "\n")
