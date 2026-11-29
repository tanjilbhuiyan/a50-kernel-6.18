#!/bin/sh
# M11.2 I8: the M6.4 device policy (tools/m64/prepare_policy.sh) with one read-only exception for the vendor cbd.
# Runs after the packaged A50 prepare unit, immediately before normal LXC start.
# M6.4 denied every block device (raw block access and mknod). The vendor cbd reads the CP firmware from
# /dev/block/by-name/radio, and container ueventd must mknod that node. LXC skips specific allow rules under a global
# allow, and its BPF access check matches request subsets, so this uses allowlist mode instead: block everything,
# allow all character devices (as before), allow read+mknod (no write) of the audited radio partition only.
# If the radio partition does not match the audit, the original M6.4 deny-all-block policy is installed unchanged.
set -eu
config=/var/lib/lxc/android/config
[ "$config" -ef /run/a50-android/config ] || {
    echo 'A50M64: REFUSE: packaged runtime config overlay is missing' >&2
    exit 1
}
[ "$(findmnt -n -o FSTYPE -T /sys/fs/cgroup)" = cgroup2 ] || {
    echo 'A50M64: REFUSE: expected unified cgroup v2' >&2
    exit 1
}
if grep -q '^lxc.cgroup2.devices\.' "$config"; then
    echo 'A50M64: REFUSE: unexpected existing device policy' >&2
    exit 1
fi
radio=""
. /usr/lib/lxc-android-config/common.sh 2>/dev/null || true
dev=$(readlink -f "$(find_partition_path radio 2>/dev/null)" 2>/dev/null || true)
# Audit (M11.1): radio is /dev/sda16, 52428800 bytes.
if [ "$dev" = /dev/sda16 ] && [ "$(cat /sys/class/block/sda16/size 2>/dev/null)" = 102400 ]; then
    radio=$(cat /sys/class/block/sda16/dev 2>/dev/null)
    echo "$radio" | grep -q -E '^[0-9]+:[0-9]+$' || radio=""
fi
if [ -n "$radio" ]; then
    cat >> "$config" <<EOF2

# M6.4 + M11.2: guest storage uses mounted filesystems. Block devices are denied except read+mknod (no write) of the
# CP firmware partition (radio, $radio) for the vendor cbd.
lxc.cgroup2.devices.deny = a
lxc.cgroup2.devices.allow = c *:* rwm
lxc.cgroup2.devices.allow = b $radio rm
EOF2
    echo "A50M64: installed block deny policy with read-only radio exception ($radio)"
else
    cat >> "$config" <<'EOF2'

# M6.4: guest storage uses mounted filesystems; no raw block writes or mknod.
lxc.cgroup2.devices.allow = a
lxc.cgroup2.devices.deny = b *:* rwm
EOF2
    echo 'A50M64: radio partition not as audited; installed the M6.4 block deny policy without exception'
fi
cat >> "$config" <<'EOF2'
lxc.log.level = DEBUG
lxc.log.file = /run/a50-m64/lxc.log
lxc.hook.mount = /bin/sh /run/a50-m64/defer_tee.sh
EOF2
