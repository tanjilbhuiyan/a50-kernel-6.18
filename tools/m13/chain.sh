#!/bin/bash
# Chain mode (owner approval 2026-12-07, "yes, chain mode"): several 6.18 test boots in a row without the stock restore in
# between; stock restore + full verification at the end of a chain and after any hang or failure.
#
#   tools/m13/chain.sh test  TAG  WIFI_IP   flash TAG (src/m10/{boot,dt}-TAG.img, collector tools/m12/collect_TAG.sh),
#                                           wait for the collector's *_DONE line, save the results, then send the phone
#                                           straight back to Download mode (sync + sysrq crash -> diag dump -> Download).
#                                           CHAIN_STAY=1: stop after the USB login and leave the phone on 6.18
#                                           (owner decision 2026-12-26; stock restore still ends the session).
#   tools/m13/chain.sh stock WIFI_IP        restore stock DTB/DTBO + baseline BOOT, read the 6.18 dumps, pre-flight,
#                                           userdata fsck, stock amplifier calibration check.
# The phone may start in Download mode, on stock (pre-flight first) or in a previous 6.18 test boot. Owner present; every
# flash is approved right before it runs (that rule is unchanged).
set -euo pipefail
R=$(cd "$(dirname "$0")/../.." && pwd); cd "$R"
SDT=reference/stock-images/dt.img; SDTBO=reference/stock-images/dtbo.img; BASE=${CHAIN_BASE:-baseline/ut-26.04-2026-10-19-aa17rf2/boot.img}  # CHAIN_BASE: stock kernel with USB access (tools/m13/stock-sleep/build-usb-image.sh)
TDTBO=reference/dt-6.18/images/dtbo.img
USB618=root@10.15.19.82
SSHO=(-o BatchMode=yes -o ConnectTimeout=6 -o ServerAliveInterval=5 -o ServerAliveCountMax=2 -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171)
REDACT=src/m13/chain.redact
log() { echo "[$(date +%T)] $*"; }
dl() { lsusb | grep -q "04e8:685d"; }
waitdl() { local t=$1 s=$(date +%s); while [ $(( $(date +%s)-s )) -lt "$t" ]; do dl && return 0; sleep 2; done; return 1; }
settle() { local t=$1 s=$(date +%s) a b; while [ $(( $(date +%s)-s )) -lt "$t" ]; do a=$(lsusb | grep "04e8:685d" | cut -c1-22 || true); sleep 10; b=$(lsusb | grep "04e8:685d" | cut -c1-22 || true); [ -n "$a" ] && [ "$a" = "$b" ] && return 0; done; return 1; }
wake_wifi() { ping -c1 -W1 -b "${1%.*}.255" >/dev/null 2>&1 || true; }
on_stock() { wake_wifi "$1"; timeout 12 ssh "${SSHO[@]}" root@"$1" 'uname -r' 2>/dev/null | grep -q '^4\.14'; }
on_618() { timeout 10 ssh "${SSHO[@]}" "$USB618" 'uname -r' 2>/dev/null | grep -q '^6\.18'; }
refresh_redact() {   # private list of saved network names/SSIDs, read on stock; never published
    timeout 15 ssh "${SSHO[@]}" root@"$1" \
        'nmcli -t -f NAME con show; grep -h "^ssid=" /etc/NetworkManager/system-connections/* 2>/dev/null | cut -d= -f2-' \
        | grep -v -E '^((lo|ril_[0-9]+|rndis0))?$' | sort -u > "$REDACT.tmp" && mv "$REDACT.tmp" "$REDACT"; chmod 600 "$REDACT"
}
to_download() {      # from wherever the phone is: Download mode, stock (pre-flight first) or a 6.18 test boot
    local ip=$1
    if dl; then settle 60 || { log "Download mode not steady"; return 1; }; return 0; fi
    if on_stock "$ip"; then
        tools/m24_preflight.sh "$ip" 2>&1 | tail -1 | grep -q "ALL CHECKS PASSED" || { log "pre-flight FAILED on stock, stop"; return 1; }
        refresh_redact "$ip"
        timeout 20 ssh "${SSHO[@]}" root@"$ip" "sync; setsid nohup sh -c 'sleep 2; systemctl reboot --reboot-argument=download' >/dev/null 2>&1 < /dev/null &" || true
    elif on_618; then
        log "6.18 test boot: sync, then restart into Download mode (images before ryr: by a crash; since saf a crash restarts normally)"
        timeout 20 ssh "${SSHO[@]}" "$USB618" "sync; setsid nohup sh -c 'sleep 2; sync; [ -d /sys/bus/platform/drivers/syscon-reboot-mode ] && systemctl reboot --reboot-argument=download || echo c > /proc/sysrq-trigger' >/dev/null 2>&1 < /dev/null &" || true
    else
        log "phone not reachable (not in Download mode, not on stock Wi-Fi, not on 6.18 USB): owner recovery to Download mode needed"
        return 1
    fi
    waitdl 120 || { log "no Download mode within 120 s"; return 1; }
    settle 60
}

cmd=${1:?usage: chain.sh test TAG WIFI_IP | chain.sh stock WIFI_IP}
case "$cmd" in
test)
    tag=${2:?tag}; ip=${3:?wifi ip}
    boot=src/m10/boot-$tag.img; dt=src/m10/dt-$tag.img; col=tools/m12/collect_$tag.sh
    raw=src/m12/$tag-raw; prefix=reference/m13-power/$tag
    [ ! -e "$raw/run.txt" ] || { log "$tag already ran ($raw/run.txt); choose a new tag"; exit 1; }
    python3 -I - "$tag" "$boot" "$dt" "$TDTBO" "$col" <<'PY'
from pathlib import Path
import hashlib, json, sys
d = json.loads(Path('reference/m13-power/%s-inputs.json' % sys.argv[1]).read_text())
missing = [name for name in sys.argv[2:] if name not in d['files']]   # review M3-R5: every file used below must be pinned
assert not missing, 'not in the record: %s' % missing
for name, v in d['files'].items():
    if name.startswith('tools/m12/run_'):
        continue                     # chain mode does not use the per-test runner
    data = Path(name).read_bytes()
    assert len(data) == v['size'] and hashlib.sha256(data).hexdigest() == v['sha256'], name
print('pinned inputs match for', sys.argv[1])
PY
    # review M3-R1: the local rollback images are verified in every entry state, not only when starting from stock
    tools/m24_preflight.sh > /dev/null 2>&1 || { log "local pre-flight (rollback images) FAILED, stop (nothing flashed)"; exit 1; }
    [ -s "$REDACT" ] || { log "no $REDACT yet (made from stock); start the chain from stock"; exit 1; }
    mkdir -p "$raw"; chmod 700 "$raw"; cp "$REDACT" "$raw/.redact"
    { log "chain test $tag boot $(sha256sum "$boot" | cut -c1-16) dt $(sha256sum "$dt" | cut -c1-16)"
      to_download "$ip"
      log "Download mode; flashing $tag DT + DTBO + BOOT with reboot"
      hd_rc=0; heimdall flash --DTB "$dt" --DTBO "$TDTBO" --BOOT "$boot" > "$raw/heimdall.txt" 2>&1 || hd_rc=$?
      tr '\r' '\n' < "$raw/heimdall.txt" | grep -E "upload successful|ERROR|failed" || true
      log "heimdall exit status $hd_rc"
    } 2>&1 | tee "$raw/run.txt"
    # review M3-R2: success needs heimdall's exit status 0 and the BOOT upload line, independent of other output
    grep -q 'heimdall exit status 0$' "$raw/run.txt" && grep -q 'BOOT upload successful' "$raw/run.txt" \
        || { log "flash did not complete; run: chain.sh stock $ip"; exit 3; }
    python3 -I tools/m54/watch_ssh.py "$raw/ssh.txt" 260 > "$raw/watch.txt" 2>&1 || { log "no 6.18 SSH within 260 s (HANG): owner recovery to Download mode, then chain.sh stock $ip" | tee -a "$raw/run.txt"; exit 2; }
    if [ "${CHAIN_STAY:-0}" = 1 ]; then log "CHAIN_STAY: $tag is up over USB; staying on 6.18 (no collector, no return)" | tee -a "$raw/run.txt"; exit 0; fi
    sum=$(sha256sum "$col" | cut -d' ' -f1)
    timeout 20 ssh "${SSHO[@]}" "$USB618" "case \"\$(uname -r)\" in 6.18*) ;; *) exit 1;; esac
        cat > /run/collect.tmp && echo '$sum  /run/collect.tmp' | sha256sum -c --quiet && mv /run/collect.tmp /run/collect_$tag.sh
        setsid nohup sh /run/collect_$tag.sh > /run/$tag-live.txt 2>&1 < /dev/null & exit 0" < "$col"
    log "collector started; waiting for the done marker (up to 1200 s; USB may drop during sleep stages)" | tee -a "$raw/run.txt"
    end=$((SECONDS + 1200)); done=1
    while [ "$SECONDS" -lt "$end" ]; do
        timeout 10 ssh "${SSHO[@]}" "$USB618" "cat /run/$tag-live.txt" > "$raw/live.tmp" 2>/dev/null && mv "$raw/live.tmp" "$raw/live.txt"
        if grep -q -E '^M1[0-9][A-Z0-9]*_(DONE|STOP|ABORT)' "$raw/live.txt" 2>/dev/null; then done=0; break; fi
        sleep 5
    done
    rm -f "$raw/live.tmp"
    if [ "$done" -ne 0 ]; then log "collector did not finish within 1200 s (HANG?): owner recovery to Download mode, then chain.sh stock $ip" | tee -a "$raw/run.txt"; exit 2; fi
    timeout 30 ssh "${SSHO[@]}" "$USB618" "cat /var/log/m13/$tag*.txt 2>/dev/null; echo ===DMESG===; dmesg" > "$raw/collector.txt" 2>&1 || true
    log "$(grep -E '^M1[0-9][A-Z0-9]*_(DONE|STOP|ABORT)' "$raw/live.txt" | tail -1)" | tee -a "$raw/run.txt"
    to_download "$ip" 2>&1 | tee -a "$raw/run.txt" || { log "could not return to Download mode; owner recovery, then chain.sh stock $ip"; exit 2; }
    log "CHAIN_READY: $tag done, phone in Download mode (next: chain.sh test NEXT_TAG $ip, or chain.sh stock $ip)" | tee -a "$raw/run.txt"
    python3 -I tools/m13/redact_raw.py "$raw" "$prefix"
    ;;
stock)
    ip=${2:?wifi ip}
    out=src/m13/chain-stock-$(date +%Y%m%d-%H%M%S); mkdir -p "$out"; chmod 700 "$out"
    { to_download "$ip"
      log "Download mode; restoring stock DTB + DTBO + baseline BOOT"
      hd_rc=0; heimdall flash --DTB "$SDT" --DTBO "$SDTBO" --BOOT "$BASE" > "$out/heimdall.txt" 2>&1 || hd_rc=$?
      tr '\r' '\n' < "$out/heimdall.txt" | grep -E "upload successful|ERROR|failed" || true
      log "heimdall exit status $hd_rc"
    } 2>&1 | tee "$out/run.txt"
    grep -q 'heimdall exit status 0$' "$out/run.txt" && grep -q 'BOOT upload successful' "$out/run.txt" \
        || { log "STOCK RESTORE INCOMPLETE: re-enter Download mode and run heimdall flash --DTB $SDT --DTBO $SDTBO --BOOT $BASE"; exit 3; }
    for i in $(seq 1 60); do on_stock "$ip" && break; sleep 4; done
    tools/m32_read_618.sh "$ip" "$out/dump.txt" 2>&1 | tee -a "$out/run.txt" || true
    tools/m24_preflight.sh "$ip" 2>&1 | sed -n '/live phone/,$p' | tee -a "$out/run.txt"
    timeout 15 ssh "${SSHO[@]}" root@"$ip" 'cat /run/e2fsck.out' 2>&1 | tee "$out/fsck.txt" | grep -E 'clean|error|e2fsck' | tee -a "$out/run.txt"
    exp=$(sed -n 's/^ *: values=//p' src/m10/b2-stock/post-b2a-calibration.txt | head -n 1)
    now=$(timeout 15 ssh "${SSHO[@]}" root@"$ip" "amixer -c 0 cget 'name=TFA Calibration'" | sed -n 's/^ *: values=//p')
    if [ -n "$exp" ] && [ "$now" = "$exp" ]; then log "stock calibration matches the private record (value not printed)"; else log "STOCK CALIBRATION DIFFERS or unreadable"; fi | tee -a "$out/run.txt"
    refresh_redact "$ip"
    if grep -q 'PRE-FLIGHT: ALL CHECKS PASSED' "$out/run.txt" && grep -q ': clean,' "$out/fsck.txt"; then
        log "CHAIN_STOCK_OK" | tee -a "$out/run.txt"
    else
        log "CHAIN_STOCK_NOT_VERIFIED: post-flight or fsck did not pass (see $out)" | tee -a "$out/run.txt"; exit 4
    fi
    ;;
*) echo "usage: chain.sh test TAG WIFI_IP | chain.sh stock WIFI_IP"; exit 2 ;;
esac
