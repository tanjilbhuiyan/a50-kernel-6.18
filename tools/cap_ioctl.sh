#!/bin/bash
# Phone-side ioctl capture (M1.3). Run as root on the baseline phone:
#   cap_ioctl.sh NAME SECONDS PATTERN [PATTERN...]
# PATTERN = pgrep -f pattern. Every matching process is traced with strace for SECONDS:
# Review M1-R3: the wakelock and every tracer (host and container) are released on normal exit, on error and on
# INT/TERM/HUP, so an interrupted capture never leaves the phone awake or a process stopped under strace.
#  - host-side processes with a host strace copied to /tmp/strace-host (not installed),
#  - Android-container processes with the container's own /bin/strace via lxc-attach.
# Output: /tmp/cap-NAME-<where>-<pid>-<comm>.txt (raw strace lines). Holds a wakelock.
# The kernel has no CONFIG_FTRACE_SYSCALLS, so strace is the only ioctl tracer.
# WARNING: attach-mode strace stops every syscall of the target. Tracing the Lomiri shell / maliit-server
# makes the UI unusable (login and input fail) until it detaches; keep UI-process captures short.
set -u
NAME=$1; SECS=$2; shift 2
LOCK=cap_ioctl_$$
pids=(); cpids=()
cleanup() {
  trap - EXIT INT TERM HUP
  for t in "${pids[@]}"; do kill -INT "$t" 2>/dev/null; done
  for t in "${cpids[@]}"; do kill -TERM "$t" 2>/dev/null; done
  lxc-attach -n android -- /system/bin/sh -c 'pkill -INT -f "^/bin/strace -f -y -s 0 -e trace=ioctl -p "' 2>/dev/null   # only this script's tracers
  sleep 1; wait 2>/dev/null
  echo "$LOCK" > /sys/power/wake_unlock 2>/dev/null
}
trap cleanup EXIT
trap 'exit 130' INT TERM HUP
echo "$LOCK" > /sys/power/wake_lock
HOSTNS=$(readlink /proc/1/ns/pid)
for pat in "$@"; do
  for p in $(pgrep -f "$pat"); do
    [ "$p" = "$$" ] && continue
    comm=$(tr -d '\n' < /proc/$p/comm | tr -c 'A-Za-z0-9._@-' '_')
    case "$comm" in bash|sh|dash|pgrep|ssh*|sshd*) continue;; esac
    if [ "$(readlink /proc/$p/ns/pid)" = "$HOSTNS" ]; then
      /tmp/strace-host -f -y -s 0 -e trace=ioctl -p "$p" -o "/tmp/cap-$NAME-host-$p-$comm.txt" 2>/dev/null &
      pids+=($!)
    else
      inner=$(awk '/^NSpid/{print $NF}' /proc/$p/status)
      ( timeout "$SECS" lxc-attach -n android -- /bin/strace -f -y -s 0 -e trace=ioctl -p "$inner" > "/tmp/cap-$NAME-cont-$p-$comm.txt" 2>&1 ) &
      cpids+=($!)
    fi
  done
done
echo "capture $NAME started $(date +%T) for ${SECS}s, host tracers: ${#pids[@]}"
sleep "$SECS"
cleanup
echo "capture $NAME done $(date +%T)"; ls -l /tmp/cap-$NAME-* 2>/dev/null | awk '{print $5, $NF}'
