#!/usr/bin/env python3
"""Build the GPU-driven MIF test or its isolated G3D governor follow-up."""

import json
import os
from pathlib import Path
import sys


ROOT = Path(__file__).resolve().parents[2]


def main():
    if len(sys.argv) == 1:
        sys.argv.append("m143g")
    if len(sys.argv) != 2 or sys.argv[1] not in {"m143g", "m143h", "m144a"}:
        raise SystemExit("usage: build_m143g.py [m143g|m143h|m144a]")
    tag = sys.argv[1]
    if tag == "m143g":
        kernel, branch, base = "mif-passive-kernel", "a50-m14-mif-passive", "m143f"
        flags = {
            "CONFIG_ARM_EXYNOS_BUS_DEVFREQ": "y",
            "CONFIG_DEVFREQ_GOV_PASSIVE": "y",
            "CONFIG_PM_DEVFREQ_EVENT": "y",
            "CONFIG_DEVFREQ_EVENT_EXYNOS_PPMU": "y",
        }
    elif tag == "m143h":
        kernel, branch, base = "gpu-ondemand-kernel", "a50-m14-gpu-ondemand", "m143g"
        flags = {}
    else:  # m144a: the M14 close-out image - persistent 70% upthreshold on top of m143h
        kernel, branch, base = "gpu-ondemand-kernel", "a50-m14-gpu-ondemand", "m143h"
        flags = {}
    os.environ["A50_KERNEL"] = f"src/m14/{kernel}"
    os.environ["A50_BRANCH"] = branch
    os.environ.pop("A50_RUNTIME_LIST", None)
    sys.path.insert(0, str(ROOT / "tools/m10"))
    import build_a1

    seed = ROOT / f"src/m10/{base}-out"
    build_a1.SEED = seed / ".config"
    build_a1.SEED_CPIO = seed / "usr/initramfs_data.cpio"
    build_a1.AUDIO = flags
    build_a1.main()
    report = ROOT / f"reference/m10-audio/{tag}-build-results.json"
    data = json.loads(report.read_text())
    data[f"config_delta_from_{base}"] = data.pop("config_delta_from_M9E2")
    (ROOT / f"reference/m12-power/{tag}-build-results.json").write_text(json.dumps(data, indent=2) + "\n")
    report.unlink()


if __name__ == "__main__":
    main()
