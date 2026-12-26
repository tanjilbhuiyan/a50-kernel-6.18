#!/bin/sh
# Install the A50 repowerd profile into the Ubuntu Touch root filesystem. One new file, nothing replaced. As root:
#   scp config-a50.xml root@phone:/run/ && ssh root@phone 'sh -s' < install.sh       then reboot the phone
# Undo: mount -o remount,rw / && rm /usr/share/repowerd/device-configs/config-a50.xml && mount -o remount,ro /
set -e
SRC=/run/config-a50.xml; DIR=/usr/share/repowerd/device-configs; DST=$DIR/config-a50.xml
[ -s $SRC ] && [ -f $DIR/config-default.xml ]
python3 -c "import sys, xml.etree.ElementTree as E; E.parse('$SRC')"
if [ -e $DST ] && ! cmp -s $SRC $DST; then echo "a different $DST exists, not touched"; exit 1; fi
mount | grep -q ' on / type ext4 (ro' && ro=1 || ro=
trap '[ -n "$ro" ] && { sync; mount -o remount,ro /; }; mount | grep " on / "' EXIT
[ -n "$ro" ] && mount -o remount,rw /
install -m 0644 -o root -g root $SRC $DST; sync
cmp $SRC $DST && ls -l $DST && echo INSTALLED
