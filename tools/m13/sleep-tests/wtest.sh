#!/bin/bash
# wtest.sh NAME WHAT: like onlyrun3 with USB off in the sleep; afterwards looks for the phone over USB and over Wi-Fi
SP=/tmp/claude-1001/s/794689561103/scratchpad; N=$1
up=$(timeout 6 bash $SP/p.sh -n 'cut -d. -f1 /proc/uptime'); echo "uptime before $up"; P=0; [ "${up:-0}" -lt 100 ] && P=105
U=0 PAD=$P timeout 110 bash $SP/onlyrun3.sh $N $2
for i in $(seq 1 12); do a=$(timeout 5 bash $SP/p.sh -n 'cut -d. -f1 /proc/uptime' 2>/dev/null); b=$(timeout 5 bash $SP/w.sh -n 'cut -d. -f1 /proc/uptime' 2>/dev/null); [ -n "$a$b" ] && break; sleep 3; done
echo "uptime after: USB ${a:-none}, Wi-Fi ${b:-none}"; lsusb | grep -E "1209|04e8" || echo "not on USB"; echo "WTEST end"
