#!/bin/bash
# up.sh: wait for the phone (USB SSH), then report how the desktop started
SP=/tmp/claude-1001/s/794689561103/scratchpad; t=$(date +%s)
for i in $(seq 1 45); do timeout 5 bash $SP/p.sh -n true 2>/dev/null && break; sleep 2; done
echo "ssh after $(( $(date +%s)-t )) s"
timeout 60 bash $SP/p.sh -n 'for i in $(seq 1 25); do pgrep -x lomiri >/dev/null && break; sleep 2; done; echo "$(uname -r) up $(cut -d. -f1 /proc/uptime) s; lomiri: $(pgrep -xc lomiri); lightdm restarts: $(systemctl show lightdm -p NRestarts --value); faults: $(dmesg | grep -cE "SError|Unhandled fault|Oops"); failed: $(systemctl --failed --no-legend | wc -l)"'
