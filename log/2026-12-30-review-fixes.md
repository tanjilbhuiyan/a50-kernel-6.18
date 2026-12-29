# 2026-12-30: fixes for the second review (image `sag`)

Source: Codex's review of M1 to M18 (`log/2026-12-30-m1-m18-review.md`). Its three blockers for the next beta were checked in the code first; all three are right.

| Finding | Fix | Test on the laptop |
|---|---|---|
| M16-R1: lengths of the sensor hub's packets not checked | kernel de9f3f21a: packet, message, block and event lengths checked, three allocations, the text of a frame ends with a zero, the size check of a command comes before its copy | `tools/review/ssp_unittest.py` runs the driver's own parser under AddressSanitizer: before 6 of 7 cases with bad memory accesses, after 7 of 7 pass. It also found two places the review does not name (text of a too short packet, one byte behind the dump buffer) |
| M11-R1: old modem copy script in the images | `build_rve.py` packs `tools/m11/efs_modem_copy.sh` | `tools/review/startup_unittest.py`: old script fails 4 of 5 cases, new one passes all |
| M6-R1: old Android mount script in the images | `build_rve.py` packs `tools/m64/mount_android_safe.sh` with the Waydroid binder names | same test, each of the mounts fails once: old script leaves mounts behind in 5 of 6, new one in none |
| M18-R1: cold boot series accepts incomplete answers | every field needed and checked, same image in every round, a lost answer is a failure | nine answers, right verdict for all |
| M18-R2: parity check passes without evidence | sleep setting and kernel log must be readable; "USB network" renamed to what is checked | on the phone |
| M18-R3, R4: drain report across restarts, log in the user's folder | a restart, a gap or a jump of the clock starts a new stretch; root-only folder, one file per image | made-up log with a hidden restart |
| M3-R5: `chain.sh` does not ask whether its files are in the record | BOOT, DTB, DTBO and collector must be pinned, checked before the phone is touched | `tools/review/chain_inputs_unittest.py`: six cases, right verdict for all |

Open from the review: M12-R4 and M12-R5 (charger, accessory power), M13-R5, M15-R1, M16-R2, M17-R1, M10-R2.
The public build under `reproduce/current/` still holds the old scripts: it reproduces beta 1. It changes with beta 2.

**Wi-Fi "not working" (owner, 00:45):** the phone was on the sleep test image `ryn` (6.18.33), which has no WPA3; the network offers WPA2 and WPA3 since 2026-12-28 and the saved
profile asks for WPA3. On `saf` (6.18.70) connected by itself 25 s after the start, 5 GHz, 80 of 80 replies from the router, no disconnect.
