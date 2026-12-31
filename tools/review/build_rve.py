#!/usr/bin/env python3
"""Build rve: image rvd plus the USB controller check (tools/review/usb_udc_check.sh) before usb-moded.service.

  python3 -I tools/review/build_rve.py rve|rvf|rvg|rvh|rvi|rvj|rvk|rvl|rvm|rvn|rvo|rvp|rvq|rvr|rvs|rvt|rvu|rvv|rvw|rvx|rvy|rvz|rwa|rwb|rwc|rwd|rwe|rwf|rwg|rwh|rwi|rwj|rwk|rwl|rwm|rwn|rwo|rwp|rwq|rwr|rws|rwt|rwu|rwv|rww|rwx|rwy|rwz|rxa|rxb|rxc|rxd|rxe|rxf|rxg|rxh|rxi|rxj|rxk|rxl|rxm|rxn|rxo|rxp|rxq|rxr|rxs|rxt|rxu|rxv|rxw|rxx|rxy|rxz|rya|ryb|ryc|ryd|rye|ryf|ryg|ryh|ryi|ryj|ryk|ryl|rym|ryn|ryo|ryp|ryq|ryr|rys|ryt|ryu|ryv|ryw|ryx|ryy|ryz|rza|rzb|rzc|rzd|rze|rzf|rzg|rzh|rzi|rzj|rzk|rzl|rzq|rzr|rzs|rzt|rzu|rzv|rzw|rzx|rzy|rzz|saa|sab|sac|sad|sae|saf|sag|sah|sai|saj|sak|sal|sam|san|sao|sap|saq|sar|sas|sat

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
rwg: rwf with the clocks, SysMMUs, CSI PHYs, I2C buses and supplies of the cameras, no camera driver yet.
rwh: rwg plus the camera driver (fimc-is2) and the camera nodes.
rwi: rwh plus the camera flash LED and the torch current fix.
rwj: rwi with what Waydroid needs: bridge, veth, legacy iptables tables, FUSE, overlayfs, TUN, uhid (config only, M17.4).
rwk: rwj with compressed swap (zram, LZ4 as stock) and memory compaction (config only, M18.2).
rwl: rwk with everyday options stock has: Bluetooth keyboards and game pads, VPN, NTFS, USB gadget functions (config only, M18.2).
rwm: rwl plus file transfer over USB (f_mtp, M12.13).
rwn to rwt: rwg to rwm again, in this order, with the camera SysMMU gates left alone (rwg crashed on them).
rwu: rwo with an I2C timeout that grows with the message length (calibration EEPROMs).
rwv: rwu that accepts the photo buffer of the camera HAL, with SysMMU markers in the panic text (diagnostic).
rww: rwv that keeps the GDC and VRA clocks of the ISP block on (freeze when the camera closes).
rwx: rww with the driver of the JPEG encoder, for saving photos.
rwp (rebuilt after rwx): rwx with the camera flash, without the debug commit in the SysMMU driver.
rwq (rebuilt after rwp): rwp with the options for Waydroid; also sets up the pafstat work once (two warnings less).
rwr, rws, rwt (rebuilt after rwq): compressed swap and binder nodes for Waydroid; remaining stock options; MTP and
/dev links for the binder nodes of Waydroid.
rwy: rwt with the scaler driver. rwz: rwy with idle camera, JPEG and video blocks switched off (freezes at start).
rxa: rwz, but every block stays on until it is released at runtime.
rxb: rwy on Linux 6.18.70 (android17-6.18-lts) instead of 6.18.33.
rxc: rxa with stock's power switch options; a domain that does not switch off is switched on again.
rxd: rxc with the WFD clock of the video block kept on.
rxe: rxd, the video driver stops the core before power off as stock does.
rxf: rxe, the test print reads the registers before the stop instead of after it.
rxg: rxc (not rxd-rxf) with automatic clock gating in the video block, as in all other blocks.
rxh: rxg with the WFD source clock of the video block kept on.
rxi: rxh, the Q-channel registers of the ISP block are saved over a power off, as on stock.
rxj: rxi without the test switches: unused camera, ISP, JPEG and video blocks are switched off by themselves.
rxk: rxj with the system sleep code of M13.6 and the dry run option pm_test; nothing sleeps by itself.
rxl: rxk, the sound DSP is stopped in order before system sleep.
rxm: rxl, the clock settings of idle blocks are restored after system sleep.
rxn: rxm, prints the interrupts which are pending at the sleep call.
rxo: rxn, the wakeup timer of the last CPU is stopped before system sleep.
rxp: rxo with a test stage which asks the power domains that are still on to switch off.
rxq: rxp, automatic clock gating of the display and sound block.
rxr: rxq, automatic clock gating of the USB block.
rxs: rxr, automatic clock gating of the storage block FSYS.
rxt: rxs, switch to keep USB powered in system sleep.
rxu: rxt, automatic clock gating of the main clock block TOP.
rxv: rxu, graphics and AI blocks can be switched off around system sleep.
rxw: rxv, stock memory and bus steps, watchdog until the resume has finished.
rxx: rxw, DVFS clocks looked up at their provider.
rxy: rxx, watchdog armed first after the sleep call, WAKEUP_STAT recorded.
rxz: rxy, the remaining firmware messages of stock (dvfs_steps bit 3).
rya: rxz, log and set the PMIC sleep modes of stock (parameter pmic, off by default).
ryb: rya, a mark and the watchdog at the first instruction after the firmware (test only).
ryc: ryb, lighter sleep modes with a timer wakeup (test only).
ryd: ryc, the deep sleep firmware call with the light registers (test only).
rye: ryd, restore the UFS protector after a system sleep.
ryf: rye, set up the UFS protector at boot.
ryg: ryf, SYS_SLEEP registers by group for the light=3 test.
ryh: ryg, RTC alarm through the PMIC interrupt.
ryi: ryh, restore the DTZPC of the always-on domains after sleep.
ryj: ryi, mask the ACPM mailbox interrupts to the AP.
ryk: ryj, test parameters light_lo and light_hi.
ryl: ryk, early copy of the APM log of the last run.
rym: ryl, trace of the main power sequencer in the light modes.
ryn: rym, leave chosen registers out of the group test.
ryo: rxb (Linux 6.18.70, without the sleep series), the USB PHY is registered again.
ryp: ryo + the 24 finished fixes of the sleep series that are not part of the sleep driver.
ryq: ryp + headset jack detection.
ryr: ryq + restart into Download mode by command.
rys: ryr + no p2p0 device, so networks are joined on wlan0.
ryt: rys + the Wi-Fi driver manages its own channel rules.
ryu: ryt + slower memory with the screen off.
ryv: ryu + the camera asks for its memory speed.
ryw: ryv + adjustable internal bus speed, test only.
ryx: ryw + sleep test driver, to measure the whole-chip idle mode, test only.
ryy: ryv + the idle internal storage sleeps.
ryz: ryy + storage link sleep between requests, as stock.
rza: ryz + the camera start does not block its own first frame.
rzb: rza + PREEMPT, as stock and gki_defconfig.
rzc: rzb + the Wi-Fi driver lists its login methods, WPA3 among them.
rzd: rzc - leftover test code of six drivers, charger work freezable.
rze: rzd + USB host mode and accessory drivers, no 5 V yet.
rzf: rze + 5 V and the host role for USB accessories.
rzg: rzf + data lines connected for USB accessories.
rzh: rzg + USB controller settings kept over a role change.
rzi: rzh + reference clock of the USB controller.
rzj: rzi + touchscreen interrupt flood slowed down.
rzk: rzj + discards inside userdata, USB PHY rails always on.
rzl: rzk + clock nodes in the SoC file, scaler binding (same drivers).
rzq: rzl + H.264 interface for Samsung's encoder library.
rzr: rzq + frame tags for Samsung's encoder library.
rzs: rzr + camera format enumeration ends.
rzt: rzs + video decoding for the Samsung decoder library.
rzu: rzt + join WPA3 Wi-Fi networks.
rzv: rzu + the decoder library can request its buffers.
rzw: rzv + SysMMU faults can be reported without a panic.
rzx: rzw + decoded pictures are mapped for reading too.
rzy: rzx + the decoder stream is flushed from the cache.
rzz: rzy + stop signal and encoder buffer sync.
saa: rzz + plane sizes of small pictures for the vendor library.
sab: saa + memory speed request of the video codec.
sac: sab + vendor plane sizes for every decoder user.
sad: sac + the hardware watchdog restarts a hung phone.
sae: sad without the crash hook of the sound driver (8fd871082, not kept: it was not the cause).
saf: sad + a crash restarts the phone normally, Download mode only in the first minute.
sag: saf + checked sensor hub packets, corrected modem copy and Android mount scripts.
sah: sag + sleep test driver of ryn, without the watchdog driver (same timer), test only.
sai: sah + CPU suspend frequency, UFS off in system sleep and coherent after it, test only.
saj: sai + access control of the power domains back before the clocks, test only.
sak: saj + grip sensor no wake-up source while it is off, test only.
sal: sak + the USB supply state follows the chip after an error (T02).
sam: sal + a flash ends after 1.5 s (T03).
san: sam + USB file copy keeps the rest of a packet (T04).
sao: san + the GPS queue uses the checked position (T05).
sap: sao + a failed start of the power driver leaves nothing behind (T06).
saq: sap + release settings (T10): no observers, normal log level, no display snapshots.
sar: saq + sleep test image sak with chosen PMU register values before the sleep.
sas: sar + clock unit registers printed before the sleep, parameter pokec.
sat: sas + only readable clock unit registers printed.
"""
import json
import os
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
if sys.argv[1:] not in (["rve"], ["rvf"], ["rvg"], ["rvh"], ["rvi"], ["rvj"], ["rvk"], ["rvl"], ["rvm"], ["rvn"], ["rvo"], ["rvp"], ["rvq"], ["rvr"], ["rvs"], ["rvt"], ["rvu"], ["rvv"], ["rvw"], ["rvx"], ["rvy"], ["rvz"], ["rwa"], ["rwb"], ["rwc"], ["rwd"], ["rwe"], ["rwf"], ["rwg"], ["rwh"], ["rwi"], ["rwj"], ["rwk"], ["rwl"], ["rwm"], ["rwn"], ["rwo"], ["rwp"], ["rwq"], ["rwr"], ["rws"], ["rwt"], ["rwu"], ["rwv"], ["rww"], ["rwx"], ["rwy"], ["rwz"], ["rxa"], ["rxb"], ["rxc"], ["rxd"], ["rxe"], ["rxf"], ["rxg"], ["rxh"], ["rxi"], ["rxj"], ["rxk"], ["rxl"], ["rxm"], ["rxn"], ["rxo"], ["rxp"], ["rxq"], ["rxr"], ["rxs"], ["rxt"], ["rxu"], ["rxv"], ["rxw"], ["rxx"], ["rxy"], ["rxz"], ["rya"], ["ryb"], ["ryc"], ["ryd"], ["rye"], ["ryf"], ["ryg"], ["ryh"], ["ryi"], ["ryj"], ["ryk"], ["ryl"], ["rym"], ["ryn"], ["ryo"], ["ryp"], ["ryq"], ["ryr"], ["rys"], ["ryt"], ["ryu"], ["ryv"], ["ryw"], ["ryx"], ["ryy"], ["ryz"], ["rza"], ["rzb"], ["rzc"], ["rzd"], ["rze"], ["rzf"], ["rzg"], ["rzh"], ["rzi"], ["rzj"], ["rzk"], ["rzl"], ["rzq"], ["rzr"], ["rzs"], ["rzt"], ["rzu"], ["rzv"], ["rzw"], ["rzx"], ["rzy"], ["rzz"], ["saa"], ["sab"], ["sac"], ["sad"], ["sae"], ["saf"], ["sag"], ["sah"], ["sai"], ["saj"], ["sak"], ["sal"], ["sam"], ["san"], ["sao"], ["sap"], ["saq"], ["sar"], ["sas"], ["sat"]):
    raise SystemExit("usage: build_rve.py rve|rvf|rvg|rvh|rvi|rvj|rvk|rvl|rvm|rvn|rvo|rvp|rvq|rvr|rvs|rvt|rvu|rvv|rvw|rvx|rvy|rvz|rwa|rwb|rwc|rwd|rwe|rwf|rwg|rwh|rwi|rwj|rwk|rwl|rwm|rwn|rwo|rwp|rwq|rwr|rws|rwt|rwu|rwv|rww|rwx|rwy|rwz|rxa|rxb|rxc|rxd|rxe|rxf|rxg|rxh|rxi|rxj|rxk|rxl|rxm|rxn|rxo|rxp|rxq|rxr|rxs|rxt|rxu|rxv|rxw|rxx|rxy|rxz|rya|ryb|ryc|ryd|rye|ryf|ryg|ryh|ryi|ryj|ryk|ryl|rym|ryn|ryo|ryp|ryq|ryr|rys|ryt|ryu|ryv|ryw|ryx|ryy|ryz|rza|rzb|rzc|rzd|rze|rzf|rzg|rzh|rzi|rzj|rzk|rzl|rzq|rzr|rzs|rzt|rzu|rzv|rzw|rzx|rzy|rzz|saa|sab|sac|sad|sae|saf|sag|sah|sai|saj|sak|sal|sam|san|sao|sap|saq|sar|sas|sat")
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
if TAG in ("saq", "saq"):  # T10: without the two observers of the bring-up, which log states and follow the kernel log without a limit
    text = updated.read_text()
    first, after = text.index("busybox chroot \"${rootmnt}\" /bin/sh -c '#!/bin/sh\n# Runs inside the new root"), text.index("# rve: save the kernel log")
    text = text[:first] + text[after:]
    text, n = re.subn(r'(?m)^busybox chroot "\$\{rootmnt\}" /bin/sh /run/a50-m64/runtime_status\.sh .*\n', "", text)
    assert n == 1 and "A50STATUS" not in text and "runtime_status" not in text
    updated.write_text(text)
subprocess.run(["sh", "-n", updated], check=True)
listing = (base / "initramfs.list").read_text()
assert listing.count(str(base / "halium-init-runtime")) == 1
runtime = stage / "initramfs.list"
listing = listing.replace(str(base / "halium-init-runtime"), str(updated))
if TAG in ("rwt", "rwy", "rwz", "rxa", "rxb", "rxc", "rxd", "rxe", "rxf", "rxg", "rxh", "rxi", "rxj", "rxk", "rxl", "rxm", "rxn", "rxo", "rxp", "rxq", "rxr", "rxs", "rxt", "rxu", "rxv", "rxw", "rxx", "rxy", "rxz", "rya", "ryb", "ryc", "ryd", "rye", "ryf", "ryg", "ryh", "ryi", "ryj", "ryk", "ryl", "rym", "ryn", "ryo", "ryp", "ryq", "ryr", "rys", "ryt", "ryu", "ryv", "ryw", "ryx", "ryy", "ryz", "rza", "rzb", "rzc", "rzd", "rze", "rzf", "rzg", "rzh", "rzi", "rzj", "rzk", "rzl", "rzq", "rzr", "rzs", "rzt", "rzu", "rzv", "rzw", "rzx", "rzy", "rzz", "saa", "sab", "sac", "sad", "sae", "saf", "sag", "sah", "sai", "saj", "sak", "sal", "sam", "san", "sao", "sap", "saq", "sar", "sas", "sat"):  # Waydroid opens /dev/anbox-*; Ubuntu Touch's own mount script links every binder node
    listed = mounts = ROOT / "src/reproduce-checkout/reference/m64-runtime/runtime7-scripts/mount_android_safe.sh"
    if TAG in ("sag", "sah", "sai", "saj", "sak", "sal", "sam", "san", "sao", "sap", "saq", "sar", "sas", "sat"):  # reviews M6-R1 and M11-R1: the corrected scripts, not the copies of the old payloads
        mounts, efs = ROOT / "tools/m64/mount_android_safe.sh", ROOT / "tools/m11/efs_modem_copy.sh"
        listing, n = re.subn(r"(?m)^(file /a50/m11/efs_modem_copy\.sh )\S+", lambda m: m[1] + str(efs), listing)
        assert n == 1
        subprocess.run(["sh", "-n", efs], check=True)
    loop = "for name in binder hwbinder vndbinder; do\n"
    text = mounts.read_text()
    assert text.count(loop) == 1 and listing.count(str(listed)) == 1
    linked = stage / "mount_android_safe.sh"
    linked.write_text(text.replace(loop, loop.replace(";", " anbox-binder anbox-hwbinder anbox-vndbinder;")))
    subprocess.run(["sh", "-n", linked], check=True)
    listing = listing.replace(str(listed), str(linked))
runtime.write_text(listing)

REBUILD = dict(zip(("rwn", "rwo", "rwp", "rwq", "rwr", "rws", "rwt", "rwu", "rwv", "rww", "rwx", "rwy", "rwz", "rxa", "rxb", "rxc", "rxd", "rxe", "rxf", "rxg", "rxh", "rxi", "rxj", "rxk", "rxl", "rxm", "rxn", "rxo", "rxp", "rxq", "rxr", "rxs", "rxt", "rxu", "rxv", "rxw", "rxx", "rxy", "rxz", "rya", "ryb", "ryc", "ryd", "rye", "ryf", "ryg", "ryh", "ryi", "ryj", "ryk", "ryl", "rym", "ryn", "ryo", "ryp", "ryq", "ryr", "rys", "ryt", "ryu", "ryv", "ryw", "ryx", "ryy", "ryz", "rza", "rzb", "rzc", "rzd", "rze", "rzf", "rzg", "rzh", "rzi", "rzj", "rzk", "rzl", "rzq", "rzr", "rzs", "rzt", "rzu", "rzv", "rzw", "rzx", "rzy", "rzz", "saa", "sab", "sac", "sad", "sae", "saf", "sag", "sah", "sai", "saj", "sak", "sal", "sam", "san", "sao", "sap", "saq", "sar", "sas", "sat"), ("rwg", "rwh", "rwi", "rwj", "rwk", "rwl", "rwm", "rwh", "rwh", "rwh", "rwh", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm", "rwm")))
LIKE = REBUILD.get(TAG, TAG)  # options and kernel tree of this image
GNSS = LIKE in ("rvi", "rvj", "rvk", "rvl", "rvm", "rvn", "rvo", "rvp", "rvq", "rvr", "rvs", "rvt", "rvu", "rvv", "rvw", "rvx", "rvy", "rvz", "rwa", "rwb", "rwc", "rwd", "rwe", "rwf", "rwg", "rwh", "rwi", "rwj", "rwk", "rwl", "rwm")
os.environ["A50_KERNEL"] = "src/m16/gnss-kernel" if GNSS else "src/m14/gpu-ondemand-kernel"
os.environ["A50_BRANCH"] = "a50-m16-gnss" if GNSS else "a50-review-fixes"
if LIKE in ("rwh", "rwi", "rwj", "rwk", "rwl", "rwm"):
    os.environ["A50_KERNEL"], os.environ["A50_BRANCH"] = "src/m17/camera-kernel", "a50-m17-camera"
if LIKE == "rwm":
    os.environ["A50_KERNEL"], os.environ["A50_BRANCH"] = "src/m17/mtp-kernel", "a50-m17-mtp"
if TAG in ("rwy", "rwz", "rxa", "rxb", "rxc", "rxd", "rxe", "rxf", "rxg", "rxh", "rxi", "rxj", "rxk", "rxl", "rxm", "rxn", "rxo", "rxp", "rxq", "rxr", "rxs", "rxt", "rxu", "rxv", "rxw", "rxx", "rxy", "rxz", "rya", "ryb", "ryc", "ryd", "rye", "ryf", "ryg", "ryh", "ryi", "ryj", "ryk", "ryl", "rym", "ryn", "ryo", "ryp", "ryq", "ryr", "rys", "ryt", "ryu", "ryv", "ryw", "ryx", "ryy", "ryz", "rza", "rzb", "rzc", "rzd", "rze", "rzf", "rzg", "rzh", "rzi", "rzj", "rzk", "rzl", "rzq", "rzr", "rzs", "rzt", "rzu", "rzv", "rzw", "rzx", "rzy", "rzz", "saa", "sab", "sac", "sad", "sae", "saf", "sag", "sah", "sai", "saj", "sak", "sal", "sam", "san", "sao", "sap", "saq", "sar", "sas", "sat"):
    os.environ["A50_KERNEL"], os.environ["A50_BRANCH"] = (
        ("src/m17/scaler-kernel", "a50-m17-scaler") if TAG == "rwy" else
        ("src/m17/lts-kernel", "a50-6.18.70-idletest") if TAG == "ryx" else
        ("src/m13/sleep70-kernel", "a50-6.18.70-sleeptest") if TAG in ("sah", "sai", "saj", "sak", "sar", "sas", "sat") else
        ("src/m17/lts-kernel", "a50-6.18.70") if TAG in ("rxb", "ryo", "ryp", "ryq", "ryr", "rys", "ryt", "ryu", "ryv", "ryw", "ryx", "ryy", "ryz", "rza", "rzb", "rzc", "rzd", "rze", "rzf", "rzg", "rzh", "rzi", "rzj", "rzk", "rzl", "rzq", "rzr", "rzs", "rzt", "rzu", "rzv", "rzw", "rzx", "rzy", "rzz", "saa", "sab", "sac", "sad", "sae", "saf", "sag", "sah", "sai", "saj", "sak", "sal", "sam", "san", "sao", "sap", "saq") else
        ("src/m13/sleep-kernel", "a50-m13-sleep") if TAG in ("rxk", "rxl", "rxm", "rxn", "rxo", "rxp", "rxq", "rxr", "rxs", "rxt", "rxu", "rxv", "rxw", "rxx", "rxy", "rxz", "rya", "ryb", "ryc", "ryd", "rye", "ryf", "ryg", "ryh", "ryi", "ryj", "ryk", "ryl", "rym", "ryn", "ryo", "ryp", "ryq", "ryr", "rys", "ryt", "ryu", "ryv", "ryw", "ryx", "ryy", "ryz", "rza", "rzb", "rzc", "rzd", "rze", "rzf", "rzg", "rzh", "rzi", "rzj", "rzk", "rzl", "rzq", "rzr", "rzs", "rzt", "rzu", "rzv", "rzw", "rzx", "rzy", "rzz", "saa", "sab", "sac", "sad", "sae", "saf", "sag", "sah", "sai", "saj", "sak", "sal", "sam", "san", "sao", "sap", "saq", "sar", "sas", "sat") else ("src/m17/pd-kernel", "a50-m17-pd"))
if TAG in ("rxb", "ryo", "ryp", "ryq", "ryr", "rys", "ryt", "ryu", "ryv", "ryw", "ryx", "ryy", "ryz", "rza", "rzb", "rzc", "rzd", "rze", "rzf", "rzg", "rzh", "rzi", "rzj", "rzk", "rzl", "rzq", "rzr", "rzs", "rzt", "rzu", "rzv", "rzw", "rzx", "rzy", "rzz", "saa", "sab", "sac", "sad", "sae", "saf", "sag", "sah", "sai", "saj", "sak", "sal", "sam", "san", "sao", "sap", "saq", "sar", "sas", "sat"):  # the compiler of this kernel version; the older one cannot protect the stack of each task
    os.environ["A50_CLANG"] = "clang-r596125"
    # from https://android.googlesource.com/platform/prebuilts/rust-toolchain/linux-x86, branch main-kernel-2026
    os.environ["A50_RUSTC"] = str(ROOT / "src/m17/rust-toolchain/1.91.1.p5/bin/rustc")
if LIKE == "rwg":
    os.environ["A50_KERNEL"], os.environ["A50_BRANCH"] = "src/m17/infra-kernel", "a50-m17-infra"
if TAG in ("rwo", "rwu", "rwv", "rww", "rwx"):  # the camera driver without the flash LED commits
    os.environ["A50_KERNEL"], os.environ["A50_BRANCH"] = "src/m17/camdrv-kernel", "a50-m17-camdrv"
if LIKE not in ("rwj", "rwk", "rwl", "rwm"):  # no legacy iptables tables
    os.environ["A50_HALIUM_CONTRACT"] = "halium-6.18-contract-nft.tsv"
os.environ["A50_RUNTIME_LIST"] = str(runtime.relative_to(ROOT))
sys.path[:0] = [str(ROOT / "tools/m10"), str(ROOT / "tools/m16")]
import build_a1  # noqa: E402  (reads the tag from argv)
import build_m16  # noqa: E402

build_m16.configure(build_a1, "q")
if TAG in ("rxb", "ryo", "ryp", "ryq", "ryr", "rys", "ryt", "ryu", "ryv", "ryw", "ryx", "ryy", "ryz", "rza", "rzb", "rzc", "rzd", "rze", "rzf", "rzg", "rzh", "rzi", "rzj", "rzk", "rzl", "rzq", "rzr", "rzs", "rzt", "rzu", "rzv", "rzw", "rzx", "rzy", "rzz", "saa", "sab", "sac", "sad", "sae", "saf", "sag", "sah", "sai", "saj", "sak", "sal", "sam", "san", "sao", "sap", "saq", "sar", "sas", "sat"):  # new in 6.18.70, without a prompt of their own
    build_a1.DERIVED = tuple(build_a1.DERIVED) + tuple(
        f"CONFIG_{n}" for n in ("AS_VERSION", "CC_VERSION_TEXT", "CLANG_VERSION", "LLD_VERSION", "RUSTC_VERSION_TEXT"))
    build_a1.AUDIO["CONFIG_ARCH_HAS_PTSHARE_TLB_INVALIDATION"] = build_a1.AUDIO["CONFIG_HAVE_EXIT_THREAD"] = "y"
build_a1.AUDIO["CONFIG_INITRAMFS_SOURCE"] = f'"{runtime}"'
build_a1.AUDIO["CONFIG_SCSC_WLAN_SAE_CONFIG"] = "y"
build_a1.AUDIO["CONFIG_SCSC_WLAN_SAE_PWE"] = "y"
if GNSS:
    build_a1.AUDIO["CONFIG_EXYNOS9610_GNSS"] = "y"
if LIKE in ("rvm", "rvn", "rvo", "rvp", "rvq", "rvr", "rvs", "rvt", "rvu", "rvv", "rvw", "rvx", "rvy", "rvz", "rwa", "rwb", "rwc", "rwd", "rwe", "rwf", "rwg", "rwh", "rwi", "rwj", "rwk", "rwl", "rwm"):
    build_a1.AUDIO["CONFIG_TYPEC"] = "y"
    build_a1.AUDIO["CONFIG_TYPEC_SM5713"] = "y"
if LIKE in ("rvk", "rvl", "rvm", "rvn", "rvo", "rvp", "rvq", "rvr", "rvs", "rvt", "rvu", "rvv", "rvw", "rvx", "rvy", "rvz", "rwa", "rwb", "rwc", "rwd", "rwe", "rwf", "rwg", "rwh", "rwi", "rwj", "rwk", "rwl", "rwm"):
    build_a1.AUDIO["CONFIG_POWER_RESET_SYSCON"] = "y"
    build_a1.AUDIO["CONFIG_POWER_RESET_SYSCON_POWEROFF"] = "y"
if LIKE in ("rvh", "rvi", "rvj", "rvk", "rvl", "rvm", "rvn", "rvo", "rvp", "rvq", "rvr", "rvs", "rvt", "rvu", "rvv", "rvw", "rvx", "rvy", "rvz", "rwa", "rwb", "rwc", "rwd", "rwe", "rwf", "rwg", "rwh", "rwi", "rwj", "rwk", "rwl", "rwm"):
    build_a1.AUDIO["CONFIG_A50_DIAG_DUMP_AFTER"] = "-1"
if LIKE in ("rvw", "rvx", "rvy", "rvz", "rwa", "rwb", "rwc", "rwd", "rwe", "rwf", "rwg", "rwh", "rwi", "rwj", "rwk", "rwl", "rwm"):
    for name in ("VFAT_FS", "EXFAT_FS", "NLS_CODEPAGE_437", "NLS_ISO8859_1", "NLS_UTF8"):
        build_a1.AUDIO[f"CONFIG_{name}"] = "y"
    build_a1.AUDIO.update({  # follow from VFAT_FS and EXFAT_FS, Kconfig defaults
        "CONFIG_FAT_FS": "y", "CONFIG_LEGACY_DIRECT_IO": "y", "CONFIG_FAT_DEFAULT_CODEPAGE": "437",
        "CONFIG_FAT_DEFAULT_IOCHARSET": '"iso8859-1"', "CONFIG_EXFAT_DEFAULT_IOCHARSET": '"utf8"'})
if LIKE in ("rvx", "rvy", "rvz", "rwa", "rwb", "rwc", "rwd", "rwe", "rwf", "rwg", "rwh", "rwi", "rwj", "rwk", "rwl", "rwm"):
    build_a1.AUDIO["CONFIG_RTC_DRV_S5M"] = "y"
    build_a1.AUDIO["CONFIG_REGMAP_IRQ"] = "y"  # selected by RTC_DRV_S5M
if LIKE in ("rwb", "rwc", "rwd", "rwe", "rwf", "rwg", "rwh", "rwi", "rwj", "rwk", "rwl", "rwm"):
    for name in ("MEDIA_SUPPORT", "MEDIA_SUPPORT_FILTER", "MEDIA_PLATFORM_SUPPORT", "V4L_MEM2MEM_DRIVERS", "VIDEO_SAMSUNG_S5P_MFC",
                 # follow from the five above
                 "MEDIA_CONTROLLER", "MEDIA_PLATFORM_DRIVERS", "VIDEO_DEV", "VIDEO_V4L2_I2C", "VIDEOBUF2_CORE", "VIDEOBUF2_V4L2",
                 "VIDEOBUF2_MEMOPS", "VIDEOBUF2_DMA_CONTIG"):
        build_a1.AUDIO[f"CONFIG_{name}"] = "y"
    build_a1.AUDIO["CONFIG_MEDIA_SUBDRV_AUTOSELECT"] = "n"
if LIKE in ("rwf", "rwg", "rwh", "rwi", "rwj", "rwk", "rwl", "rwm"):
    build_a1.AUDIO["CONFIG_A50_CAMLIB_TEST"] = "y"
if LIKE in ("rwh", "rwi", "rwj", "rwk", "rwl", "rwm"):
    build_a1.AUDIO["CONFIG_VIDEO_EXYNOS9610_FIMC_IS2"] = "y"
    build_a1.AUDIO["CONFIG_VIDEO_V4L2_SUBDEV_API"] = "y"
if TAG in ("rwx", "rwp", "rwq", "rwr", "rws", "rwt", "rwy", "rwz", "rxa", "rxb", "rxc", "rxd", "rxe", "rxf", "rxg", "rxh", "rxi", "rxj", "rxk", "rxl", "rxm", "rxn", "rxo", "rxp", "rxq", "rxr", "rxs", "rxt", "rxu", "rxv", "rxw", "rxx", "rxy", "rxz", "rya", "ryb", "ryc", "ryd", "rye", "ryf", "ryg", "ryh", "ryi", "ryj", "ryk", "ryl", "rym", "ryn", "ryo", "ryp", "ryq", "ryr", "rys", "ryt", "ryu", "ryv", "ryw", "ryx", "ryy", "ryz", "rza", "rzb", "rzc", "rzd", "rze", "rzf", "rzg", "rzh", "rzi", "rzj", "rzk", "rzl", "rzq", "rzr", "rzs", "rzt", "rzu", "rzv", "rzw", "rzx", "rzy", "rzz", "saa", "sab", "sac", "sad", "sae", "saf", "sag", "sah", "sai", "saj", "sak", "sal", "sam", "san", "sao", "sap", "saq", "sar", "sas", "sat"):
    build_a1.AUDIO["CONFIG_VIDEO_EXYNOS_SMFC"] = "y"
    build_a1.AUDIO["CONFIG_V4L2_MEM2MEM_DEV"] = "y"  # selected by it
if LIKE in ("rwg", "rwh", "rwi", "rwj", "rwk", "rwl", "rwm"):
    build_a1.AUDIO["CONFIG_PHY_EXYNOS_MIPI_VIDEO"] = "y"
    build_a1.AUDIO["CONFIG_REGULATOR_S2MPB03"] = "y"
if LIKE in ("rwj", "rwk", "rwl", "rwm"):  # Waydroid; waydroid-net.sh prefers iptables-legacy
    for name in """
        BRIDGE BRIDGE_IGMP_SNOOPING CGROUP_PIDS FS_STACK FUSE_FS FUSE_IO_URING FUSE_PASSTHROUGH
        INET_DIAG_DESTROY INET_UDP_DIAG IP6_NF_FILTER IP6_NF_IPTABLES_LEGACY IP6_NF_MANGLE IP6_NF_NAT
        IP6_NF_RAW IP6_NF_SECURITY IP6_NF_TARGET_HL IP_NF_FILTER IP_NF_IPTABLES_LEGACY IP_NF_MANGLE
        IP_NF_MATCH_AH IP_NF_MATCH_ECN IP_NF_MATCH_TTL IP_NF_NAT IP_NF_RAW IP_NF_SECURITY IP_NF_TARGET_REJECT
        LLC NETFILTER_XTABLES_LEGACY NETFILTER_XT_MATCH_BPF NETFILTER_XT_NAT NETFILTER_XT_TARGET_MASQUERADE
        NETFILTER_XT_TARGET_NETMAP NETFILTER_XT_TARGET_NOTRACK NETFILTER_XT_TARGET_REDIRECT
        NETFILTER_XT_TARGET_TRACE NFT_FIB NFT_FIB_INET NFT_FIB_IPV4 NFT_FIB_IPV6 NF_CONNTRACK_EVENTS
        NF_CT_NETLINK OVERLAY_FS OVERLAY_FS_REDIRECT_ALWAYS_FOLLOW STP TUN UHID VETH
    """.split():
        build_a1.AUDIO[f"CONFIG_{name}"] = "y"
if TAG in ("rwr", "rws", "rwt", "rwy", "rwz", "rxa", "rxb", "rxc", "rxd", "rxe", "rxf", "rxg", "rxh", "rxi", "rxj", "rxk", "rxl", "rxm", "rxn", "rxo", "rxp", "rxq", "rxr", "rxs", "rxt", "rxu", "rxv", "rxw", "rxx", "rxy", "rxz", "rya", "ryb", "ryc", "ryd", "rye", "ryf", "ryg", "ryh", "ryi", "ryj", "ryk", "ryl", "rym", "ryn", "ryo", "ryp", "ryq", "ryr", "rys", "ryt", "ryu", "ryv", "ryw", "ryx", "ryy", "ryz", "rza", "rzb", "rzc", "rzd", "rze", "rzf", "rzg", "rzh", "rzi", "rzj", "rzk", "rzl", "rzq", "rzr", "rzs", "rzt", "rzu", "rzv", "rzw", "rzx", "rzy", "rzz", "saa", "sab", "sac", "sad", "sae", "saf", "sag", "sah", "sai", "saj", "sak", "sal", "sam", "san", "sao", "sap", "saq", "sar", "sas", "sat"):  # Waydroid runs its own Android next to the vendor's
    build_a1.AUDIO["CONFIG_ANDROID_BINDER_DEVICES"] = '"binder,hwbinder,vndbinder,anbox-binder,anbox-hwbinder,anbox-vndbinder"'
    # Android's runtime checks null accesses with process_vm_readv; without it Waydroid's Android restarts forever
    build_a1.AUDIO["CONFIG_CROSS_MEMORY_ATTACH"] = "y"
if TAG in ("rwy", "rwz", "rxa", "rxb", "rxc", "rxd", "rxe", "rxf", "rxg", "rxh", "rxi", "rxj", "rxk", "rxl", "rxm", "rxn", "rxo", "rxp", "rxq", "rxr", "rxs", "rxt", "rxu", "rxv", "rxw", "rxx", "rxy", "rxz", "rya", "ryb", "ryc", "ryd", "rye", "ryf", "ryg", "ryh", "ryi", "ryj", "ryk", "ryl", "rym", "ryn", "ryo", "ryp", "ryq", "ryr", "rys", "ryt", "ryu", "ryv", "ryw", "ryx", "ryy", "ryz", "rza", "rzb", "rzc", "rzd", "rze", "rzf", "rzg", "rzh", "rzi", "rzj", "rzk", "rzl", "rzq", "rzr", "rzs", "rzt", "rzu", "rzv", "rzw", "rzx", "rzy", "rzz", "saa", "sab", "sac", "sad", "sae", "saf", "sag", "sah", "sai", "saj", "sak", "sal", "sam", "san", "sao", "sap", "saq", "sar", "sas", "sat"):  # preview images inside photos
    build_a1.AUDIO["CONFIG_VIDEO_EXYNOS_SCALER"] = "y"
if LIKE in ("rwk", "rwl", "rwm"):  # the vendor fstab sets up /dev/zram0
    for name in """
        COMPACTION LZ4_COMPRESS LZO_COMPRESS MIGRATION ZRAM ZRAM_BACKEND_LZ4 ZRAM_BACKEND_LZO
        ZRAM_DEF_COMP_LZ4 ZSMALLOC
    """.split():
        build_a1.AUDIO[f"CONFIG_{name}"] = "y"
    build_a1.AUDIO["CONFIG_COMPACT_UNEVICTABLE_DEFAULT"] = '1'
    build_a1.AUDIO["CONFIG_ZRAM_DEF_COMP"] = '"lz4"'
    build_a1.AUDIO["CONFIG_ZSMALLOC_CHAIN_SIZE"] = '8'
if LIKE in ("rwl", "rwm"):  # on in the stock config
    for name in """
        BPF_JIT BPF_JIT_DEFAULT_ON CRYPTO_LIB_ARC4 CRYPTO_LIB_CHACHA CRYPTO_LIB_CHACHA20POLY1305
        CRYPTO_LIB_CHACHA_ARCH CRYPTO_LIB_CURVE25519 CRYPTO_LIB_CURVE25519_GENERIC CRYPTO_LIB_POLY1305
        CRYPTO_LIB_POLY1305_ARCH CRYPTO_XTS EXECMEM HIDRAW HID_ACRUX HID_ACRUX_FF HID_DRAGONRISE HID_ELECOM
        HID_EMS_FF HID_GREENASIA HID_GYRATION HID_KEYTOUCH HID_KYE HID_LCPOWER HID_MAGICMOUSE HID_MULTITOUCH
        HID_NINTENDO HID_ORTEK HID_PANTHERLORD HID_PETALYNX HID_PRIMAX HID_SAITEK HID_SMARTJOYPLUS
        HID_SPEEDLINK HID_SUNPLUS HID_TIVO HID_TOPSEED HID_TWINHAN HID_WALTOP HID_WIIMOTE HID_ZEROPLUS
        HID_ZYDACRON IP_MULTICAST L2TP MACVLAN NET_CLS NET_CLS_BPF NET_SCHED NET_SCH_FIFO NET_SCH_FQ_CODEL
        NET_UDP_TUNNEL NTFS3_FS PPP PPPOE PPPOE_HASH_BITS_4 PPP_ASYNC PPP_DEFLATE PPP_MPPE SCHED_INFO SLHC
        TASKSTATS TASK_DELAY_ACCT USB_CONFIGFS_F_FS USB_CONFIGFS_MASS_STORAGE USB_CONFIGFS_NCM USB_F_FS
        USB_F_MASS_STORAGE USB_F_NCM VLAN_8021Q WIREGUARD
    """.split():
        build_a1.AUDIO[f"CONFIG_{name}"] = "y"
    build_a1.AUDIO["CONFIG_PPPOE_HASH_BITS"] = '4'
if LIKE == "rwm":
    build_a1.AUDIO["CONFIG_USB_CONFIGFS_F_MTP"] = "y"
    build_a1.AUDIO["CONFIG_USB_F_MTP"] = "y"
if TAG in ("rxk", "rxl", "rxm", "rxn", "rxo", "rxp", "rxq", "rxr", "rxs", "rxt", "rxu", "rxv", "rxw", "rxx", "rxy", "rxz", "rya", "ryb", "ryc", "ryd", "rye", "ryf", "ryg", "ryh", "ryi", "ryj", "ryk", "ryl", "rym", "ryn", "ryo", "ryp", "ryq", "ryr", "rys", "ryt", "ryu", "ryv", "ryw", "ryx", "ryy", "ryz", "rza", "rzb", "rzc", "rzd", "rze", "rzf", "rzg", "rzh", "rzi", "rzj", "rzk", "rzl", "rzq", "rzr", "rzs", "rzt", "rzu", "rzv", "rzw", "rzx", "rzy", "rzz", "saa", "sab", "sac", "sad", "sae", "saf", "sag", "sah", "sai", "saj", "sak", "sal", "sam", "san", "sao", "sap", "saq", "sar", "sas", "sat"):
    for name in ("PM_DEBUG", "PM_ADVANCED_DEBUG", "PM_SLEEP_DEBUG"):
        build_a1.AUDIO[f"CONFIG_{name}"] = "y"
if TAG in ("ryr", "rys", "ryt", "ryu", "ryv", "ryw", "ryx", "ryy", "ryz", "rza", "rzb", "rzc", "rzd", "rze", "rzf", "rzg", "rzh", "rzi", "rzj", "rzk", "rzl", "rzq", "rzr", "rzs", "rzt", "rzu", "rzv", "rzw", "rzx", "rzy", "rzz", "saa", "sab", "sac", "sad", "sae", "saf", "sag", "sah", "sai", "saj", "sak", "sal", "sam", "san", "sao", "sap", "saq", "sar", "sas", "sat"):  # restart into Download mode by command
    build_a1.AUDIO["CONFIG_SYSCON_REBOOT_MODE"] = build_a1.AUDIO["CONFIG_REBOOT_MODE"] = "y"
if TAG in ("rzb", "rzc", "rzd", "rze", "rzf", "rzg", "rzh", "rzi", "rzj", "rzk", "rzl", "rzq", "rzr", "rzs", "rzt", "rzu", "rzv", "rzw", "rzx", "rzy", "rzz", "saa", "sab", "sac", "sad", "sae", "saf", "sag", "sah", "sai", "saj", "sak", "sal", "sam", "san", "sao", "sap", "saq", "sar", "sas", "sat"):  # threads can preempt the kernel, as on stock
    build_a1.AUDIO["CONFIG_PREEMPT"] = "y"
    build_a1.DERIVED += tuple(f"CONFIG_{p}{k}_{o}" for p in ("ARCH_INLINE", "INLINE") for k in ("_READ", "_SPIN", "_WRITE") for o in ("LOCK", "UNLOCK", "TRYLOCK")) + (
        "CONFIG_PREEMPT", "CONFIG_TASKS_RCU", "CONFIG_UNINLINE_SPIN_UNLOCK")
if TAG in ("rzd", "rze", "rzf", "rzg", "rzh", "rzi", "rzj", "rzk", "rzl", "rzq", "rzr", "rzs", "rzt", "rzu", "rzv", "rzw", "rzx", "rzy", "rzz", "saa", "sab", "sac", "sad", "sae", "saf", "sag", "sah", "sai", "saj", "sak", "sal", "sam", "san", "sao", "sap", "saq", "sar", "sas", "sat"):  # the camera driver replaced its test
    build_a1.AUDIO["CONFIG_A50_CAMLIB_TEST"] = "n"
if TAG in ("rze", "rzf", "rzg", "rzh", "rzi", "rzj", "rzk", "rzl", "rzq", "rzr", "rzs", "rzt", "rzu", "rzv", "rzw", "rzx", "rzy", "rzz", "saa", "sab", "sac", "sad", "sae", "saf", "sag", "sah", "sai", "saj", "sak", "sal", "sam", "san", "sao", "sap", "saq", "sar", "sas", "sat"):  # USB accessories, the classes of the stock kernel
    for name in ("USB", "USB_ROLE_SWITCH", "USB_DWC3_DUAL_ROLE", "USB_XHCI_HCD", "USB_XHCI_PLATFORM", "USB_STORAGE", "USB_HID", "USB_HIDDEV", "USB_PRINTER",
                 "USB_ANNOUNCE_NEW_DEVICES", "SND_USB", "SND_USB_AUDIO", "USB_NET_DRIVERS", "USB_USBNET", "USB_RTL8152", "USB_NET_AX8817X", "USB_NET_AX88179_178A",
                 "USB_NET_CDCETHER", "USB_NET_CDC_NCM", "USB_NET_SMSC75XX", "USB_NET_SMSC95XX", "USB_SERIAL", "USB_SERIAL_FTDI_SIO", "USB_SERIAL_PL2303"):
        build_a1.AUDIO[f"CONFIG_{name}"] = "y"
    build_a1.DERIVED += ("CONFIG_AX88796B_PHY", "CONFIG_FIXED_PHY", "CONFIG_FWNODE_MDIO", "CONFIG_HID_CHICONY", "CONFIG_MDIO_BUS", "CONFIG_MII", "CONFIG_NET_SELFTESTS",
                         "CONFIG_OF_MDIO", "CONFIG_PHYLIB", "CONFIG_PHYLINK", "CONFIG_SMSC_PHY", "CONFIG_SWPHY", "CONFIG_USB_ARMLINUX", "CONFIG_USB_BELKIN",
                         "CONFIG_USB_AUTOSUSPEND_DELAY", "CONFIG_USB_DEFAULT_", "CONFIG_USB_NET_CDC_SUBSET", "CONFIG_USB_NET_NET1080", "CONFIG_USB_NET_ZAURUS",
                         "CONFIG_USB_RTL8153_ECM", "CONFIG_USB_DWC3_GADGET")  # the last one: dual role replaces it
if TAG in ("sad", "sae", "saf", "sag", "sal", "sam", "san", "sao", "sap", "saq"):  # the kernel feeds the watchdog from its start on, then systemd; 60 s because heavy load can hold systemd up
    for name in ("WATCHDOG", "WATCHDOG_CORE", "WATCHDOG_HANDLE_BOOT_ENABLED", "S3C2410_WATCHDOG"):
        build_a1.AUDIO[f"CONFIG_{name}"] = "y"
    cmdline = re.search(r'^CONFIG_CMDLINE="(.*)"$', (ROOT / "reproduce/current/config").read_text(), re.M).group(1)
    build_a1.AUDIO["CONFIG_WATCHDOG_OPEN_TIMEOUT"] = "0"
    options = " s3c2410_wdt.tmr_atboot=1 systemd.watchdog_sec=60"
    build_a1.AUDIO["CONFIG_CMDLINE"] = f'"{cmdline.removesuffix(options)}{options}"'
if TAG in ("saq", "saq"):  # T10: normal log level, services log to the journal only, no display snapshots
    for option in ("loglevel=7 ", "ignore_loglevel ", "printk.devkmsg=on ", "systemd.log_target=kmsg ", "systemd.journald.forward_to_kmsg=1 ", "systemd.show_status=1 "):
        assert build_a1.AUDIO["CONFIG_CMDLINE"].count(option) == 1, option
        build_a1.AUDIO["CONFIG_CMDLINE"] = build_a1.AUDIO["CONFIG_CMDLINE"].replace(option, "")
    build_a1.AUDIO["CONFIG_FB_A50_DIAGNOSTICS"] = "n"
build_a1.OUT = ROOT / f"src/m10/{TAG}-out"
build_a1.main()
results = json.loads((ROOT / f"reference/m10-audio/{TAG}-build-results.json").read_text())
(ROOT / f"reference/m12-power/{TAG}-build-results.json").write_text(json.dumps(results, indent=2) + "\n")
