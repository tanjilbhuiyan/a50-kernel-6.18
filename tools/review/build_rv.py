#!/usr/bin/env python3
"""Build the review-fix image rv<letter>: the m16q configuration on branch a50-review-fixes (docs/13-code-review.md).

  python3 -I tools/review/build_rv.py rva

Kernel: src/m14/gpu-ondemand-kernel at a50-review-fixes (a50-m16-sensors + the ledger fixes). Config: exactly the
m16q deltas (tools/m16/build_m16.py configure 'q') plus, for review M9-R2, CONFIG_SCSC_WLAN_SAE_CONFIG and
CONFIG_SCSC_WLAN_SAE_PWE: M12.10 enabled WPA3/SAE only in the M12 builder (tools/m12/build_m1210c.py), so every
m14/m15/m16 build had SAE compiled out again. Also runs the review host harnesses. Never flashes.
Runtime: rvd adds a temporary PC-mode override to rvb. Other tags use the same initramfs list as m16q (src/m12/i10-runtime), which now embeds the review-fixed
tools/m94/efs_addresses.sh (M9-R1); that is the only payload difference to m16q, so the builder's runtime guard is
passed through its explicit opt-in (A50_RUNTIME_LIST) instead of being relaxed.
"""
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
TAG = sys.argv[1] if len(sys.argv) > 1 else ""
if not (TAG.startswith("rv") and len(TAG) == 3 and TAG[2].isalpha()):
    raise SystemExit("usage: build_rv.py rv<letter>")

os.environ["A50_KERNEL"] = "src/m14/gpu-ondemand-kernel"
os.environ["A50_BRANCH"] = "a50-review-fixes"
os.environ["A50_RUNTIME_LIST"] = "src/m12/i10-runtime/initramfs.list"
sys.path[:0] = [str(ROOT / "tools/m10"), str(ROOT / "tools/m16")]
import build_a1  # noqa: E402  (reads TAG from argv: outputs src/m10/{boot,dt}-TAG.img)
import build_m16  # noqa: E402

build_m16.configure(build_a1, "q")
if TAG == "rvd":
    # Restore only the stock-tested PC fallback for this diagnostic boot.
    base = ROOT / "src/m12/i10-runtime"
    stage = ROOT / "src/m12/rvd-runtime"
    init = (base / "halium-init-runtime").read_text()
    original = "# M12.5 I10: no usb-moded -f -r override; usb-moded uses the real cable state."
    override = """printf 'USB_MODED_ARGS=-f\\n' > "${rootmnt}/run/usb-moded/90-force-pc.conf" """
    assert init.count(original) == 1
    stage.mkdir(exist_ok=True)
    updated = stage / "halium-init-runtime"
    updated.write_text(init.replace(original, override.rstrip()))
    subprocess.run(["sh", "-n", updated], check=True)
    listing = (base / "initramfs.list").read_text()
    assert listing.count(str(base / "halium-init-runtime")) == 1
    runtime = stage / "initramfs.list"
    runtime.write_text(listing.replace(str(base / "halium-init-runtime"), str(updated)))
    os.environ["A50_RUNTIME_LIST"] = str(runtime.relative_to(ROOT))
    build_a1.AUDIO["CONFIG_INITRAMFS_SOURCE"] = f'"{runtime}"'
build_a1.AUDIO["CONFIG_SCSC_WLAN_SAE_CONFIG"] = "y"
build_a1.AUDIO["CONFIG_SCSC_WLAN_SAE_PWE"] = "y"
kernel = ROOT / os.environ["A50_KERNEL"]
for test in ("tools/review/sm5713_unittest.py",):
    subprocess.run(["python3", "-I", str(ROOT / test), str(kernel)], check=True)
build_a1.OUT = ROOT / f"src/m10/{TAG}-out"
build_a1.main()
results = json.loads((ROOT / f"reference/m10-audio/{TAG}-build-results.json").read_text())
(ROOT / f"reference/m12-power/{TAG}-build-results.json").write_text(json.dumps(results, indent=2) + "\n")
