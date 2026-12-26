#!/bin/sh
# M17.2 step 1, on the phone as root, image rwf: does Samsung's camera library run on 6.18?
#   camlib_test.sh one STEP     check, load, start_ddk, start_rta, stop_ddk or stop_rta
#   camlib_test.sh all          all steps in the order of the emulator test; stops at the first failure
# The camera hardware stays off. The log is written to disk before every step: a freeze shows the step.
C=/sys/kernel/debug/a50-camlib/cmd; L=/home/phablet/camlib-test.log
[ -w $C ] || { echo "FAIL: not image rwf"; exit 1; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Oops|WARNING:'; }
step() {
	echo "$(date +%T) $1" >> $L; sync
	f=$(faults); n=$(dmesg | wc -l)
	if echo "$1" > $C 2>/dev/null; then r=PASS; else r=FAIL; fi
	sleep 1; [ "$(faults)" = "$f" ] || r=FAIL
	echo "$1: $r, new faults $(( $(faults) - f ))" | tee -a $L
	dmesg | tail -n +$((n + 1)) | grep -a a50-camlib | cut -c1-150 | tee -a $L
	sync; [ $r = PASS ]
}
case "$1" in
one) step "$2";;
all) for s in check load start_ddk stop_ddk start_ddk start_rta stop_rta stop_ddk; do step $s || exit 1; done; echo "ALL PASS";;
*) echo "usage: $0 one STEP | all"; exit 2;;
esac
