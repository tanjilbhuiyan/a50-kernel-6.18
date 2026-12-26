#!/usr/bin/env python3
"""Build rve: image rvd plus the USB controller check (tools/review/usb_udc_check.sh) before usb-moded.service.

  python3 -I tools/review/build_rve.py rve|rvf|rvg|rvh|rvi|rvj|rvk|rvl|rvm|rvn|rvo|rvp|rvq|rvr|rvs|rvt|rvu|rvv|rvw|rvx|rvy|rvz|rwa|rwb|rwc|rwd|rwe|rwf

Same kernel branch, config and runtime as rvd; only the init script in the initramfs changes. Never flashes.
rvf: the same runtime with the s2mpu09-acpm fix on the kernel branch (one rail out of range no longer fails the probe).
rvg: rvf with LDO40 (rt5665 MICVDD) writable, so the core can set its 3.3 V.
rvh: rvg without the 900 s timed dump (still dumps on panic), to keep working on 6.18 between tests.
rvi: rvh plus the GNSS driver (M16.3, branch a50-m16-gnss).
rvj: rvi plus the sensor hub IIO buffer fix (M16.2).
rvk: rvj plus restart and power-off through the PMU (syscon-reboot, syscon-poweroff; M12.11).
rvl: rvk plus LDO42 (rt5665 AVDD) writable: sound after a PMIC reset.
rvm: rvl plus the USB-C port set to sink only (typec/sm5713.c).
rvn: rvm plus the negative K divider fix for the MMC PLL.
rvo: rvn plus the microSD clock fixed at the proven 100 MHz.
rvp: rvo without the 15 s heartbeat of the first-light diagnostics (a50_diag.c).
rvq: rvp plus the microSD data timeout of the vendor kernel, 200 ms (M15.3).
rvr: rvq with 600 ms.
rvs: rvr plus the plug interrupt of the charger (M12.5).
rvt: rvs, the interrupt handler also clears the fuel-gauge events.
rvu: rvt with the microSD card at 200 MHz and the clock dividers of the vendor kernel (DT only).
rvv: rvu with the alias mmc2, so the card is mmcblk2 (DT only).
rvw: rvv with FAT32 and exFAT, the formats of ordinary cards (config only).
rvx: rvw with the PMIC clock (rtc-s5m over ACPM), to be started by hand (TEST ONLY).
rvy: rvx with the clock driver started at boot.
rvz: rvy with the clocks and SysMMUs of the video codec block, no codec driver yet.
rwa: rvz that keeps the register clock of the codec clock block on.
rwb: rwa with the video codec driver (s5p-mfc, M17.1).
rwc: rwb with the codec firmware below its buffers.
rwd: rwc with the addresses under the codec firmware reserved.
rwe: rwd that keeps the first frame of every video format; HEVC encoder keeps to the bit rate.
rwf: rwe plus the camera library test (M17.2, TEST ONLY; does nothing until a command is written to debugfs).
"""
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
if sys.argv[1:] not in (["rve"], ["rvf"], ["rvg"], ["rvh"], ["rvi"], ["rvj"], ["rvk"], ["rvl"], ["rvm"], ["rvn"], ["rvo"], ["rvp"], ["rvq"], ["rvr"], ["rvs"], ["rvt"], ["rvu"], ["rvv"], ["rvw"], ["rvx"], ["rvy"], ["rvz"], ["rwa"], ["rwb"], ["rwc"], ["rwd"], ["rwe"], ["rwf"]):
    raise SystemExit("usage: build_rve.py rve|rvf|rvg|rvh|rvi|rvj|rvk|rvl|rvm|rvn|rvo|rvp|rvq|rvr|rvs|rvt|rvu|rvv|rvw|rvx|rvy|rvz|rwa|rwb|rwc|rwd|rwe|rwf")
TAG = sys.argv[1]
base, stage = ROOT / "src/m12/rvd-runtime", ROOT / f"src/m12/{TAG}-runtime"

check = (ROOT / "tools/review/usb_udc_check.sh").read_text()
assert "A50USB_EOF" not in check
anchor = "# M6.4: runtime-only Android mount and device policy.\n"
hook = f"""# rve: save the kernel log and retry dwc3 when no USB device controller registered.
mkdir -p "${{rootmnt}}/run/a50-usb" "${{rootmnt}}/run/systemd/system/usb-moded.service.d"
cat > "${{rootmnt}}/run/a50-usb/check.sh" <<'A50USB_EOF'
{check}A50USB_EOF
cat > "${{rootmnt}}/run/systemd/system/a50-usb-udc-check.service" <<'A50USB_EOF'
[Unit]
Description=A50 6.18: check that a USB device controller registered
DefaultDependencies=no
After=local-fs.target systemd-udev-settle.service
[Service]
Type=oneshot
RemainAfterExit=yes
TimeoutStartSec=20
ExecStart=/bin/bash /run/a50-usb/check.sh
A50USB_EOF
cat > "${{rootmnt}}/run/systemd/system/usb-moded.service.d/93-a50-usb-udc-check.conf" <<'A50USB_EOF'
[Unit]
Wants=a50-usb-udc-check.service
After=a50-usb-udc-check.service
A50USB_EOF
"""
init = (base / "halium-init-runtime").read_text()
assert init.count(anchor) == 1
stage.mkdir(exist_ok=True)
updated = stage / "halium-init-runtime"
updated.write_text(init.replace(anchor, hook + anchor))
subprocess.run(["sh", "-n", updated], check=True)
listing = (base / "initramfs.list").read_text()
assert listing.count(str(base / "halium-init-runtime")) == 1
runtime = stage / "initramfs.list"
runtime.write_text(listing.replace(str(base / "halium-init-runtime"), str(updated)))

GNSS = TAG in ("rvi", "rvj", "rvk", "rvl", "rvm", "rvn", "rvo", "rvp", "rvq", "rvr", "rvs", "rvt", "rvu", "rvv", "rvw", "rvx", "rvy", "rvz", "rwa", "rwb", "rwc", "rwd", "rwe", "rwf")
os.environ["A50_KERNEL"] = "src/m16/gnss-kernel" if GNSS else "src/m14/gpu-ondemand-kernel"
os.environ["A50_BRANCH"] = "a50-m16-gnss" if GNSS else "a50-review-fixes"
os.environ["A50_RUNTIME_LIST"] = str(runtime.relative_to(ROOT))
sys.path[:0] = [str(ROOT / "tools/m10"), str(ROOT / "tools/m16")]
import build_a1  # noqa: E402  (reads the tag from argv)
import build_m16  # noqa: E402

build_m16.configure(build_a1, "q")
build_a1.AUDIO["CONFIG_INITRAMFS_SOURCE"] = f'"{runtime}"'
build_a1.AUDIO["CONFIG_SCSC_WLAN_SAE_CONFIG"] = "y"
build_a1.AUDIO["CONFIG_SCSC_WLAN_SAE_PWE"] = "y"
if GNSS:
    build_a1.AUDIO["CONFIG_EXYNOS9610_GNSS"] = "y"
if TAG in ("rvm", "rvn", "rvo", "rvp", "rvq", "rvr", "rvs", "rvt", "rvu", "rvv", "rvw", "rvx", "rvy", "rvz", "rwa", "rwb", "rwc", "rwd", "rwe", "rwf"):
    build_a1.AUDIO["CONFIG_TYPEC"] = "y"
    build_a1.AUDIO["CONFIG_TYPEC_SM5713"] = "y"
if TAG in ("rvk", "rvl", "rvm", "rvn", "rvo", "rvp", "rvq", "rvr", "rvs", "rvt", "rvu", "rvv", "rvw", "rvx", "rvy", "rvz", "rwa", "rwb", "rwc", "rwd", "rwe", "rwf"):
    build_a1.AUDIO["CONFIG_POWER_RESET_SYSCON"] = "y"
    build_a1.AUDIO["CONFIG_POWER_RESET_SYSCON_POWEROFF"] = "y"
if TAG in ("rvh", "rvi", "rvj", "rvk", "rvl", "rvm", "rvn", "rvo", "rvp", "rvq", "rvr", "rvs", "rvt", "rvu", "rvv", "rvw", "rvx", "rvy", "rvz", "rwa", "rwb", "rwc", "rwd", "rwe", "rwf"):
    build_a1.AUDIO["CONFIG_A50_DIAG_DUMP_AFTER"] = "-1"
if TAG in ("rvw", "rvx", "rvy", "rvz", "rwa", "rwb", "rwc", "rwd", "rwe", "rwf"):
    for name in ("VFAT_FS", "EXFAT_FS", "NLS_CODEPAGE_437", "NLS_ISO8859_1", "NLS_UTF8"):
        build_a1.AUDIO[f"CONFIG_{name}"] = "y"
    build_a1.AUDIO.update({  # follow from VFAT_FS and EXFAT_FS, Kconfig defaults
        "CONFIG_FAT_FS": "y", "CONFIG_LEGACY_DIRECT_IO": "y", "CONFIG_FAT_DEFAULT_CODEPAGE": "437",
        "CONFIG_FAT_DEFAULT_IOCHARSET": '"iso8859-1"', "CONFIG_EXFAT_DEFAULT_IOCHARSET": '"utf8"'})
if TAG in ("rvx", "rvy", "rvz", "rwa", "rwb", "rwc", "rwd", "rwe", "rwf"):
    build_a1.AUDIO["CONFIG_RTC_DRV_S5M"] = "y"
    build_a1.AUDIO["CONFIG_REGMAP_IRQ"] = "y"  # selected by RTC_DRV_S5M
if TAG in ("rwb", "rwc", "rwd", "rwe", "rwf"):
    for name in ("MEDIA_SUPPORT", "MEDIA_SUPPORT_FILTER", "MEDIA_PLATFORM_SUPPORT", "V4L_MEM2MEM_DRIVERS", "VIDEO_SAMSUNG_S5P_MFC",
                 # follow from the five above
                 "MEDIA_CONTROLLER", "MEDIA_PLATFORM_DRIVERS", "VIDEO_DEV", "VIDEO_V4L2_I2C", "VIDEOBUF2_CORE", "VIDEOBUF2_V4L2",
                 "VIDEOBUF2_MEMOPS", "VIDEOBUF2_DMA_CONTIG"):
        build_a1.AUDIO[f"CONFIG_{name}"] = "y"
    build_a1.AUDIO["CONFIG_MEDIA_SUBDRV_AUTOSELECT"] = "n"
if TAG == "rwf":
    build_a1.AUDIO["CONFIG_A50_CAMLIB_TEST"] = "y"
build_a1.OUT = ROOT / f"src/m10/{TAG}-out"
build_a1.main()
results = json.loads((ROOT / f"reference/m10-audio/{TAG}-build-results.json").read_text())
(ROOT / f"reference/m12-power/{TAG}-build-results.json").write_text(json.dumps(results, indent=2) + "\n")
