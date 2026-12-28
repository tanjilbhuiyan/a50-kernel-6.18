# M17.3, on the phone as root: hands-free recording test. vidrec_test.sh WIDTH HEIGHT SECONDS (program: vidrec.c in /data/local/tmp of the Android container)
A=/run/vr.log; T=/data/local/tmp
n=$(dmesg | wc -l)
lxc-attach -n android -- /system/bin/logcat -c
timeout 25 lxc-attach -n android -- $T/vidrec 0 $1 $2 $3 $T/v.mp4
lxc-attach -n android -- /system/bin/logcat -d > $A
ls -la /android/data/local/tmp/v.mp4 | awk '{print "file",$5}'
echo "== android"; grep -aE " [EW] .*(v4l2|Codec|OMX|ExynosVideo|EXYNOS|MFC|H264)" $A | cut -c1-190 | uniq -f 6 | head -30
echo "== kernel"; dmesg | tail -n +$((n+1)) | grep -iE "mfc|SError|Unhandled|Oops|fault|WARN" | cut -c1-170 | head -20
