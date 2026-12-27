#!/bin/sh
# lpmset.sh GROUPS: test only, sets registers of stock's boot list on the running phone (gone after a restart)
# d = power supply waiting times, g = clock gating in the buses and the small ones
w() { v=$(busybox devmem $1); n=$(printf '0x%08X' $(( (v & ~$2) | ($3 & $2) ))); busybox devmem $1 32 $n; echo "$1 $v -> $(busybox devmem $1)"; }
case $1 in *d*) w 0x1186361c 0xfffff 0x1200; w 0x1186363c 0xfffff 0x1200; w 0x1186365c 0xfffff 0x900;; esac
case $1 in *g*) for b in 0x11810104 0x12010104 0x10910104 0x10810104 0x14810104 0x13410104 0x10010104 0x13010104; do w $b 0xffffffff 0xffffffff; done
w 0x118610a8 0x1 0x1; w 0x120f31cc 0x7 0x6; w 0x120f31d0 0x7 0x6; w 0x10900840 0x1ff 0x1; w 0x10800840 0x1ff 0x1;; esac
