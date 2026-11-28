#!/bin/sh
# M11.1 read-only stock reads (4.14 only; run as root by run_m111_stock.sh, owner present). Lists, never writes:
# vendor rc service blocks for the modem daemons, the CP firmware partition (name, size, sha256 of the raw partition),
# modem device nodes / net interfaces / sysfs, modem processes and their ELF class, the NAMES of files they hold open
# under EFS/CPEFS/radio (never contents), and modem kernel lines still in the ring buffer. No getprop dump (IMEI).
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 4.14.194*) ;; *) echo "not stock"; exit 1;; esac
capture() { printf '\nCMD:'; printf ' %s' "$@"; printf '\n'; timeout 120 "$@" 2>&1; printf 'RC=%s\n' "$?"; }
la() { capture lxc-attach -n android -- /system/bin/sh -c "$1"; }
printf 'M111_STOCK uptime=%s\n' "$(cut -d' ' -f1 /proc/uptime)"
printf '\nM111_RC\n'
la 'for f in $(grep -l -E "cbd|cpboot|rild|ril-daemon|rfs|secril|modem" /vendor/etc/init/*.rc /vendor/etc/init/hw/*.rc 2>/dev/null); do
      echo "== $f"; awk "/^service /{p=(\$0 ~ /cbd|cpboot|ril|rfs|modem/)} /^on /{p=0} p" "$f"; done'
printf '\nM111_PARTITIONS\n'
capture sh -c 'ls -l /dev/disk/by-partlabel/ | grep -i -E "radio|modem|cp_|nv|efs|persist" | sed "s/.* \([^ ]*\) -> \(.*\)/\1 -> \2/"'
for n in RADIO radio MODEM modem CP_DEBUG; do
    p=/dev/disk/by-partlabel/$n
    [ -e "$p" ] && capture sh -c "printf '%s size=%s ' $n \$(blockdev --getsize64 $p); sha256sum $p | cut -d' ' -f1"
done
printf '\nM111_NODES\n'
capture sh -c 'ls -l /dev/umts* /dev/ipc* /dev/smd* /dev/drb /dev/ramdump_memshare /dev/mcu_ipc* /dev/oem_ipc* /dev/multipdp* 2>&1 | head -n 60'
capture sh -c 'ip -br link | grep -v -E "^(lo|wlan|p2p|swlan|dummy|sit|ip6|ip_vti|ip6_vti|epdg|docker)" | sed -E "s/([0-9a-f]{2}:){5}[0-9a-f]{2}/<mac>/g"'
capture sh -c 'ls /sys/class/ | grep -i -E "modem|sec|ril|mif"; ls -d /sys/devices/platform/*mif* /sys/devices/platform/*shmem* /sys/devices/platform/*mcu_ipc* 2>/dev/null'
printf '\nM111_PROCESSES\n'
la 'for p in $(ps -A -o PID,NAME | grep -i -E "cbd|rild|ril-daemon|rfs|secril|modem" | grep -v grep | awk "{print \$1}"); do
      e=$(readlink /proc/$p/exe); c=$(od -An -tx1 -j4 -N1 /proc/$p/exe 2>/dev/null | tr -d " ")
      echo "PROC pid=$p user=$(stat -c %U /proc/$p) class=$c exe=$e cmd=$(tr "\0" " " < /proc/$p/cmdline | cut -c1-120)"
  done'
printf '\nM111_OPEN_FILES (names only)\n'
la 'for p in $(ps -A -o PID,NAME | grep -i -E "cbd|rild|ril-daemon|rfs|secril|modem" | grep -v grep | awk "{print \$1}"); do
      echo "== pid $p $(cat /proc/$p/comm)"; ls -l /proc/$p/fd 2>/dev/null | sed -n "s/.* -> //p" | grep -E "efs|cpefs|radio|umts|ipc|smd|nv|modem|by-name|block" | sort -u
  done'
la 'ls -l /mnt/vendor/efs /mnt/vendor/cpefs 2>&1 | awk "{print \$1, \$3, \$4, \$NF}" | head -n 60'
printf '\nM111_KERNEL\n'
capture sh -c "dmesg | grep -a -i -E 'mif:|modem|cp_|shmem|mcu_ipc|cpif|ss310|s337|smc' | head -n 120"
printf '\nM111_DONE\n'
