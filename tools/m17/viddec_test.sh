# M17.3, on the phone as root: hands-free decoding test. viddec_test.sh FILE CODEC surface|buffer [HASHFILE|-] [seek] (files in /data/local/tmp of the Android container)
A=/tmp/vd.log; T=/data/local/tmp; f=$1; shift; h=${3:--}; [ "$h" = - ] || h=$T/$h
n=$(dmesg | wc -l)
lxc-attach -n android -- /system/bin/logcat -c
timeout 50 lxc-attach -n android -- $T/viddec $T/$f $1 $2 $h $4
lxc-attach -n android -- /system/bin/logcat -d > $A
echo "== android"; grep -aE " [EWF] .*(v4l2|Codec|OMX|ExynosVideo|EXYNOS|MFC|H264|DEBUG)" $A | cut -c1-190 | uniq -f 6 | head -${LINES_MAX:-14}
echo "== kernel"; dmesg | tail -n +$((n+1)) | grep -iE "mfc|SError|Unhandled|Oops|fault|WARN" | cut -c1-170 | head -20
