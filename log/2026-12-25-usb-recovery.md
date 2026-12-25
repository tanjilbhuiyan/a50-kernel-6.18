# A50 USB recovery, 2026-12-25

Loaded karpathy-guidelines, caveman-compress, linux-phone-porting and
reverse-engineer-anything. Main a55dcf0, shared ACK a50-usb 4fbb731f5,
review worktree a50-review-fixes 2041268b9. Both kernel trees clean.

- rvb USB verified via enp6s0f3u1 at 21:38:13
  (`src/m12/rvb-raw.q8T17j/watch.txt`). Sensor completion at uptime 178,
  faults=0. Restore verified at 22:11:19. The runner matched the entire
  marker without its uptime field. Updated the match and tested it on the
  rvb and m16q live captures.
- Owner reports USB missing on rvb 22:24, rvc 22:34 and m16q 22:40.
  Local sha256sum confirmed identical BOOT and DT for rvb and rvc.
  m16q USB SSH passed Dec 17 at 16:40:24. Owner reports two retries
  without an intervening verified restore. Stock uploads at 22:49:10
  were followed by a Wi-Fi interruption. The laptop later saw 04e8:685d.
- After owner boot and temporary PC override per docs/06-workflow.md, USB
  SSH worked at 10.15.19.82. tools/m24_preflight.sh verified live stock
  4.14.194, booted at 23:38:54, BOOT, DTB and DTBO matched, battery 58%.
  /run/e2fsck.out clean (7,992 files), TFA calibration matched the private
  record. USB online 0, AC online 1, UDC configured. usb-moded declined
  developer_mode at 10.611 s and forced PC state at 481.897 s. NetworkManager
  reported ssid-not-found and supplicant CONN_FAILED on stock. Cause open.
- journalctl -b -2 -u usb-moded (22:39 boot, snapd reports 6.18.33) retained
  five I/O errors at /usr/libexec/ubports-usb-moded-configurator line 88.
  The script writes CONTROLLER to g1/UDC at that line. This precedes
  usb_moded starting. A PC fallback can address cable classification.
  Recurrent bind errors would require controller diagnostics. The two
  other failed boots lack conclusive service evidence.
- rvd tests the same temporary USB_MODED_ARGS=-f as the working stock
  session. Check USB NIC, SSH, UDC and journal on the same cable and port.
  A single successful attachment is insufficient to establish reliability.
  Keep the timed recovery available on loss of access.

Built with python3 -I tools/review/build_rv.py rvd on 2041268b9.
BOOT 417979ecd68c66ab…, DT e08a83c422624d7d…, manifest
reference/m12-power/rvd-build-results.json. Compared all 380 cpio entries
by name, metadata and payload. Only init differs. Runtime in src/m12/rvd-runtime,
config in src/m10/rvd-out/.config. Pending owner confirmation for the flash.

## rvd live boot, December 25–26

Owner go received. Ran `bash tools/m16/run_m16.sh 10.15.19.82 '' rvd`.
Preflight verified stock at 61% and the runner checked all pinned image
hashes. Three uploads succeeded. USB SSH verified at 23:53:48 on
6.18.33-a50-diag+. Local evidence in `src/m12/rvd-raw.mJ9quy`.

- The watcher initially saw stock's interface and DHCP was interrupted by
  the reboot. The later SSH verification checked the kernel version.
- usb-moded reported forced PC at 31.719 s, fallback to undefined at 31.733 s
  and a developer_mode request while busy at 33.783 s. The gadget then
  reported configured and SSH worked. USB online=1, AC online=0 on this run,
  so there is no controlled demonstration of the override rescuing a
  charger-classified 6.18 connection.
- Wi-Fi obtained DHCP. Initial host SSH failed with incomplete ARP.
  Phone-to-host ping passed twice over wlan0, then strict host-key SSH
  from the laptop over Wi-Fi returned the test kernel. Power save on.
- Sensor collector completed at uptime 177 with faults=0. The 968-byte
  sensor specification digest matched rvb. Wi-Fi connected, phy_sae=1,
  nm_sae=0. No charging errors reported.

15 USB SSH samples over 94–891 seconds reported configured, USB online,
AC offline, service active and zero sampled bind errors or kernel faults.
Download detected at 00:08:25. All three baseline uploads succeeded
at 00:08:43. Stock exposed a Samsung USB device. USB SSH timed out
during the dump read and pre-flight. Runner=1 collector=0 stock=1.
Manual verification pending with the owner.

After the owner reapplied the stock override, manual USB SSH verified
4.14.194 booted 00:08:56, 100% Full. tools/m24_preflight.sh 10.15.19.82
passed all live hashes, /run/e2fsck.out clean (8,014 files), TFA calibration
matched. tools/m32_read_618.sh recovered the 900 s dump, SHA-256
fd5fee9b5fad28e709bdf48d359a9ee2029d7bbcb11f01f2187e5ed1d93bfd6e.
Exit 4 because the Linux version banner is absent. The retained lines show
forced PC at 31.719 s and three 6.18.33-a50-diag+ samples. Treat dump
identity as unverified. Automated run.txt reflects the earlier SSH timeout.
