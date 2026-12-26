#!/bin/sh
# Ask lomiri-location-service for positions for SECONDS (default 35) and report counts only: mailbox interrupts,
# satellites in view and the best SNR. Never prints a position, NMEA or satellite geometry. Runs on the phone as root.
#   ssh root@phone 'sh -s 35' < tools/m16/gnss_session.sh
D=${1:-35}
irq() { awk '/11a00000|gnss-/ {n = 0; for (i = 2; i <= 9; i++) n += $i; printf "%s=%d ", $NF, n}' /proc/interrupts; }
log() { timeout 10 /android/system/bin/logcat -d -T "$t0" 2>/dev/null; }
echo "service: $(timeout 5 lomiri-location-serviced-cli --bus system --get --property state 2>&1 | head -1)"
t0=$(TZ=UTC date '+%m-%d %H:%M:%S.000')   # the container logs in UTC; line counts break when the ring wraps
echo "before $(irq)"
cat > /run/gnss-session.py <<'PY'
import sys, time, dbus
S = "com.lomiri.location.Service"
bus = dbus.SystemBus()
try:
    o = bus.get_object(S, "/com/lomiri/location/Service", introspect=False)
    p = o.CreateSessionForCriteria(True, False, False, False, 100.0, False, False, False, dbus_interface=S, signature="bbbbdbbb", timeout=20)
    s = bus.get_object(S, p, introspect=False)
    s.StartPositionUpdates(dbus_interface=S + ".Session", timeout=10)
    print("session started", flush=True)
    time.sleep(float(sys.argv[1]))
    s.StopPositionUpdates(dbus_interface=S + ".Session", timeout=10)
    print("session stopped")
except dbus.DBusException as e:
    print("session failed:", e.get_dbus_name())
PY
chmod 644 /run/gnss-session.py
su phablet -c "python3 /run/gnss-session.py $D" &
i=0; while [ $i -lt "$D" ]; do sleep 5; i=$((i + 5)); echo "t=$i $(irq)"; done; wait
rm -f /run/gnss-session.py
log > /run/gnss-log.txt
echo "satellite reports=$(grep -c 'gnssSvStatusCb' /run/gnss-log.txt) max in view=$(grep -oE 'num_svs: [0-9]+' /run/gnss-log.txt | grep -oE '[0-9]+' | sort -n | tail -1) best snr=$(grep -oE 'snr: [0-9.]+' /run/gnss-log.txt | cut -d' ' -f2 | sort -n | tail -1) nmea=$(grep -c gnssNmeaCb /run/gnss-log.txt) position callbacks=$(grep -c 'gnssLocationCb' /run/gnss-log.txt)"
echo "daemon errors:"; grep -aE 'gpsd|gnss@2.0' /run/gnss-log.txt | grep -a 'Critical' | grep -aviE 'lat|lon' | cut -c42-150 | sort | uniq -c | sort -rn | head -8
rm -f /run/gnss-log.txt
dmesg | grep -a 'exynos9610-gnss' | tail -4
echo "faults=$(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Oops')"
