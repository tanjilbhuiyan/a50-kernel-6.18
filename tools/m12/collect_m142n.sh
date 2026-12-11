#!/bin/sh
# M14.2 m142n: read-only. The kernel logs the bootloader FVMap at ACPM probe (A50FVMAP lines); collect them.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
OUT=/var/log/m13/m142n.txt
mkdir -p /var/log/m13 2>/dev/null
: > "$OUT"
i=0
while [ "$(systemctl is-system-running 2>/dev/null)" != running ] && [ $i -lt 75 ]; do sleep 2; i=$((i + 1)); done
dmesg | grep -a -E 'A50FVMAP|A50ACPM framework' > "$OUT"
printf 'M142N_DONE lines=%s\n' "$(wc -l < "$OUT")"
dmesg | grep -a -E 'A50FVMAP|A50ACPM framework' | head -60
