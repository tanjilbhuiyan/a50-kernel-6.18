#!/bin/sh
# Outdoor GNSS recorder, runs detached on the phone (no cable needed):  gnss_record.sh SECONDS OUTFILE
# Every 10 s: satellites in view, used in the fix, best SNR, NMEA and position callbacks so far. The log stream goes
# through mawk only (unbuffered, or nothing shows for minutes); no position, NMEA or satellite geometry is stored.
D=${1:?seconds}; OUT=${2:?output file}; W=/run/gnss-record; mkdir -p $W
cat > $W/session.py <<'PY'
import sys, time, dbus
S = "com.lomiri.location.Service"
bus = dbus.SystemBus()
o = bus.get_object(S, "/com/lomiri/location/Service", introspect=False)
p = o.CreateSessionForCriteria(True, False, False, False, 100.0, False, False, False, dbus_interface=S, signature="bbbbdbbb", timeout=20)
s = bus.get_object(S, p, introspect=False)
s.StartPositionUpdates(dbus_interface=S + ".Session", timeout=10)
time.sleep(float(sys.argv[1]))
s.StopPositionUpdates(dbus_interface=S + ".Session", timeout=10)
PY
chmod 755 $W; chmod 644 $W/session.py
echo "GNSS_REC_START $(uname -r) seconds=$D $(date +%T)" > "$OUT"
su phablet -c "python3 $W/session.py $D" >> "$OUT" 2>&1 &
timeout "$D" /android/system/bin/logcat -T 1 2>/dev/null | mawk -W interactive '
function bits(m,  c) { c = 0; while (m > 0) { c += m % 2; m = int(m / 2) } return c }
function out() { printf "t=%d view=%d used=%d snr=%.1f nmea=%d positions=%d\n", now - t0, view, used, snr, nmea, pos; fflush(); snr = 0; view = 0; used = 0 }
BEGIN { t0 = last = systime() }
{ now = systime() }
/gnssNmeaCb/ { nmea++ }
/gnssLocationCb/ { if (!pos++) { printf "FIRST_POSITION t=%d\n", now - t0; fflush() } }
match($0, /num_svs: [0-9]+/) { v = substr($0, RSTART + 9, RLENGTH - 9) + 0; if (v > view) view = v; if (!sv++ && v) { printf "FIRST_SATELLITES t=%d\n", now - t0; fflush() } }
match($0, /snr: [0-9.]+/) { v = substr($0, RSTART + 5, RLENGTH - 5) + 0; if (v > snr) snr = v }
match($0, /used_in_fix_mask: [0-9]+/) { v = bits(substr($0, RSTART + 18, RLENGTH - 18) + 0); if (v > used) used = v }
now - last >= 10 { out(); last = now }
END { out() }' >> "$OUT"
wait
echo "FAULTS $(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Oops') $(dmesg | grep -a 'exynos9610-gnss' | grep -c -E 'interrupt|failed|dropped|bad')" >> "$OUT"
echo "GNSS_REC_DONE $(date +%T)" >> "$OUT"; rm -rf $W
