#!/bin/sh
# M17.2, on the phone as root, image rwh or later: first steps of the camera driver.
#   camera_test.sh nodes | "sensor 0" | "sensor 1" | "sensor 2" | "sensor 4" | chain
#   camera_test.sh all     every step in this order; stops at the first kernel fault
# Sensors: 0 rear main, 1 front, 2 rear depth, 4 rear wide.
# Needs the static program camtest next to this script (source: tools/m17/camtest.c). Not in /run: no programs there.
# The log is written to disk before every step: a freeze shows the step.
D=$(dirname "$0"); L=/home/phablet/camera-test.log
[ -e /dev/video101 ] || { echo "FAIL: no camera devices, not image rwh?"; exit 1; }
[ -x "$D/camtest" ] || { echo "FAIL: $D/camtest is missing"; exit 1; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Oops|WARNING:|PAGE FAULT'; }
rails() { for r in /sys/class/regulator/regulator.*; do case "$(cat $r/name)" in *CAM*|vdd_ldo37|vdd_ldo44) printf '%s=%s ' "$(cat $r/name)" "$(cat $r/state)";; esac; done; echo; }
step() {
	echo "$(date +%T) $1" >> $L; sync
	f=$(faults); n=$(dmesg | wc -l)
	# shellcheck disable=SC2086
	timeout 30 "$D/camtest" $1 | tee -a $L
	sleep 1; new=$(( $(faults) - f ))
	echo "$1: new faults $new, rails after: $(rails)" | tee -a $L
	dmesg | tail -n +$((n + 1)) >> $L
	dmesg | tail -n +$((n + 1)) | grep -a -iE 'rev:|version|ERR\]|fail|timeout|abort|sysmmu' | cut -c1-150 | head -25
	sync; [ $new = 0 ]
}
case "$1" in
nodes|chain|"sensor "[0124]) step "$1";;
all) for s in nodes "sensor 0" "sensor 1" "sensor 2" "sensor 4" chain; do step "$s" || { echo "STOPPED at: $s"; exit 1; }; done; echo "all steps done, details in $L";;
*) echo "usage: $0 nodes | \"sensor N\" | chain | all"; exit 2;;
esac
