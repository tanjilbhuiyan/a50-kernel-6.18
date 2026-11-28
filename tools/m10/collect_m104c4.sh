#!/bin/sh
# M10.4 C4: do the 32-bit vendor services stay up with CONFIG_COMPAT_32BIT_TIME=y? (started detached by run_m104c4.sh)
# C3 strace: the compat clock_gettime syscall returned ENOSYS (vDSO fallback under the erratum 858921 CNTVCT trap), so
# libc++ threw system_error and six 32-bit hwbinder services crash-looped. One variable vs B2b5: that config symbol.
# The ADR-0005 PulseAudio overlay stays in place for this boot. Read-only: service states + ELF class (as C2), crash
# buffer count, audio HAL registration and fds, kernel restarts. No mixer, PulseAudio or HAL change.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
capture() { printf '\nCMD:'; printf ' %s' "$@"; printf '\n'; timeout 60 "$@" 2>&1; printf 'RC=%s\n' "$?"; }
wait_up() { while read -r up rest < /proc/uptime; do [ "${up%%.*}" -ge "$1" ] && break; sleep 1; done; }
la() { capture lxc-attach -n android -- /system/bin/sh -c "$1"; }
capture uname -r
capture sh -c 'zcat /proc/config.gz 2>/dev/null | grep -E "COMPAT_32BIT_TIME|HIGH_RES_TIMERS"'
wait_up 150
capture cat /proc/uptime
printf '\nM104C4_SERVICES\n'
la '
for kv in $(getprop | sed -n "s/^\[init\.svc\.\([^]]*\)\]: \[\([^]]*\)\]$/\1=\2/p"); do
  n=${kv%%=*}; s=${kv#*=}
  p=$(grep -h "^service $n " /system/etc/init/*.rc /vendor/etc/init/*.rc /odm/etc/init/*.rc /system_ext/etc/init/*.rc 2>/dev/null | head -n 1 | cut -d" " -f3)
  c=$( [ -n "$p" ] && [ -r "$p" ] && od -An -tx1 -j4 -N1 "$p" | tr -d " ")
  echo "SVC $n state=$s class=${c:-?} bin=${p:-?}"
done'
printf '\nM104C4_AUDIO_HAL\n'
la 'p=$(pidof android.hardware.audio.service); echo pid=$p; getprop init.svc.vendor.audio-hal; ls -l /proc/$p/fd 2>/dev/null | grep -E "snd|binder" ; lshal 2>/dev/null | grep -i -E "audio|cas|drm|omx|camera" | head -n 20'
printf '\nM104C4_CRASHES\n'
la 'logcat -b crash -d | grep -c "Fatal signal"; logcat -b crash -d | tail -n 8'
capture sh -c "dmesg | grep -a -c 'received signal 11'; dmesg | grep -a 'received signal 11' | sed -E \"s/.*Service '([^']*)'.*/\\1/\" | sort | uniq -c"
capture sh -c "dmesg | grep -c -E 'Unable to handle|SError|Internal error|BUG:'"
rm -f /run/m104c4-expect
printf '\nM104C4_DONE\n'
