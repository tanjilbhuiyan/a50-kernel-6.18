#!/bin/bash
# One button-free 6.18 test cycle (owner present, cable plugged in, phone in UT on the baseline):
#  pre-flight -> software reboot to Download -> flash our DTB+DTBO + TEST boot.img WITH reboot -> wait until 6.18 sends
#  the phone back to Download mode -> roll back stock DTB+DTBO + baseline BOOT WITH reboot -> wait for UT -> read the dump
#  -> pre-flight. If 6.18 does not come back to Download mode within WAIT_S, it stops and prints the manual recovery.
#   tools/m32_run_test.sh TEST_BOOT_IMG OUT_DUMP_FILE [PHONE_IP] [WAIT_S]
set -euo pipefail
IMG=${1:?usage: m32_run_test.sh TEST_BOOT_IMG OUT_DUMP_FILE [PHONE_IP] [WAIT_S]}; OUTF=${2:?}; IP=${3:-192.168.0.171}; WAIT=${4:-120}
R=$(cd "$(dirname "$0")/.." && pwd); cd "$R"
DT=${DT_IMG:-src/m31/dt.img}; DTBO=reference/dt-6.18/images/dtbo.img
SDT=reference/stock-images/dt.img; SDTBO=reference/stock-images/dtbo.img; BASE=baseline/ut-26.04-2026-10-19-aa17rf2/boot.img
RB="heimdall flash --DTB $SDT --DTBO $SDTBO --BOOT $BASE"
# Waits until the Download-mode USB device number has not changed for 10 s (the link can re-enumerate right after 6.18 resets).
settle() { local t=$1 s=$(date +%s) a b; while [ $(( $(date +%s)-s )) -lt "$t" ]; do a=$(lsusb | grep "04e8:685d" | cut -c1-22 || true); sleep 10; b=$(lsusb | grep "04e8:685d" | cut -c1-22 || true); [ -n "$a" ] && [ "$a" = "$b" ] && return 0; done; return 1; }
dl() { lsusb | grep -q "04e8:685d"; }
waitdl() { local t=$1 s=$(date +%s); while [ $(( $(date +%s)-s )) -lt "$t" ]; do dl && return 0; sleep 2; done; return 1; }
echo "[$(date +%T)] test image $IMG $(sha256sum "$IMG" | cut -c1-16)"
# Review M3-R1: both entry modes verify the local rollback images and the exact test inputs before anything is flashed.
# Each test input must be pinned by its build record (tools/verify_test_inputs.py); ALLOW_UNPINNED=1 overrides that
# second check only, never the rollback check.
tools/m24_preflight.sh > /dev/null 2>&1 || { tools/m24_preflight.sh | grep -E "^FAIL|PRE-FLIGHT" || true; echo "local pre-flight (rollback images) FAILED, stop (nothing flashed)"; exit 1; }
if ! python3 -I tools/verify_test_inputs.py "$IMG" "$DT" "$DTBO"; then
  [ "${ALLOW_UNPINNED:-}" = 1 ] || { echo "test inputs not verified against a build record, stop (nothing flashed)"; exit 1; }
  echo "[$(date +%T)] ALLOW_UNPINNED=1: flashing unpinned test inputs"
fi
# START_IN_DL=1: the phone is already in Download mode, on the baseline (nothing flashed since the last verified restore).
if [ -z "${START_IN_DL:-}" ]; then
tools/m24_preflight.sh "$IP" 2>&1 | tail -1 | grep -q "ALL CHECKS PASSED" || { echo "pre-flight FAILED, stop"; exit 1; }
timeout 20 ssh -o BatchMode=yes -o HostKeyAlias=192.168.0.171 root@"$IP" "sync; setsid nohup sh -c 'sleep 2; systemctl reboot --reboot-argument=download' >/dev/null 2>&1 < /dev/null &" || true
waitdl 90 || { echo "phone did not reach Download mode by software, stop"; exit 1; }
else settle 60 || { echo "START_IN_DL: phone not steadily in Download mode, stop (nothing flashed)"; exit 1; }; echo "[$(date +%T)] START_IN_DL: already in Download mode; local checks passed, no live pre-flight or software reboot"; fi
sleep 3; echo "[$(date +%T)] Download mode; flashing our DT + test BOOT with reboot"
# Review M3-R2: success is heimdall's exit status; the filtered text is information only.
FLOG=$(mktemp); trap 'rm -f "$FLOG" "${RBLOG:-}"' EXIT
flash_rc=0; heimdall flash --DTB "$DT" --DTBO "$DTBO" --BOOT "$IMG" >"$FLOG" 2>&1 || flash_rc=$?
tr '\r' '\n' <"$FLOG" | grep -E "upload successful|ERROR|failed" || true
if [ "$flash_rc" -ne 0 ]; then
  echo "[$(date +%T)] heimdall exit status $flash_rc"
  echo "[$(date +%T)] TEST FLASH FAILED (partitions may be half-written). The phone may show Samsung's 'An error has occurred"
  echo "  while updating the device software' screen: that is a Download-type mode. Re-enter Download mode if needed and run:"
  echo "  heimdall flash --DTB $SDT --DTBO $SDTBO --BOOT $BASE --no-reboot   (then restart, run the pre-flight)"; exit 3; fi
sleep 8
if waitdl "$WAIT"; then echo "[$(date +%T)] Download mode detected after test boot (automatic or owner recovery)"; else
  echo "[$(date +%T)] NO Download mode within ${WAIT}s: 6.18 did not dump. Manual recovery: Vol Down+Power until black, then"
  echo "  Vol Up+Vol Down while plugging in, Vol Up; then run: heimdall flash --DTB $SDT --DTBO $SDTBO --BOOT $BASE"; exit 2; fi
settle 60 || { echo "[$(date +%T)] USB connection did not settle within 60s; NOT starting the rollback. Run: $RB"; exit 3; }
RBLOG=$(mktemp); if ! heimdall flash --DTB "$SDT" --DTBO "$SDTBO" --BOOT "$BASE" >"$RBLOG" 2>&1; then
  tr '\r' '\n' <"$RBLOG" | grep -v -E '^[[:space:]]*[0-9]+%|^$' | tail -8
  echo "[$(date +%T)] ROLLBACK FAILED. Nothing retried: a failed handshake leaves the Download session stuck, and a replug does not clear it."
  echo "  Re-enter Download mode with the key combo (this overwrites the test log), then run: $RB"; exit 3; fi
tr '\r' '\n' <"$RBLOG" | grep -E "upload successful|ERROR|failed" || true
echo "[$(date +%T)] rolled back (stock DT, baseline BOOT); waiting for UT"
for i in $(seq 1 60); do ssh -o BatchMode=yes -o ConnectTimeout=5 -o HostKeyAlias=192.168.0.171 root@"$IP" true 2>/dev/null && break; sleep 4; done
# A manual recovery can erase the dump. That must not skip verification of
# the stock restore; keep evidence failure separate from restore failure.
dump_rc=0
tools/m32_read_618.sh "$IP" "$OUTF" "$IMG" || dump_rc=$?
postflight_rc=0
tools/m24_preflight.sh "$IP" 2>&1 | sed -n '/live phone/,$p' || postflight_rc=$?
if [ "$postflight_rc" -ne 0 ]; then
  echo "post-flight FAILED after stock restore (dump readout rc=$dump_rc)"
  exit "$postflight_rc"
fi
if [ "$dump_rc" -ne 0 ]; then
  echo "dump readout failed (rc=$dump_rc); stock restore post-flight passed"
  exit "$dump_rc"
fi
