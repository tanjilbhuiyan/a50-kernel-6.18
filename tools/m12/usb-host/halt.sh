# does the idle controller still stop? a = as built, b = clock period corrected, d = suspend PHY bit off, e = both
O=/run/a50-halt.txt; exec > $O 2>&1; M=/sys/kernel/debug/usb/13200000.usb/mode; trap 'echo device > $M; echo END' EXIT
for t in a b d e a b d e; do n=$(dmesg | wc -l); echo host > $M; sleep 0.6
 case $t in b|e) python3 -I /run/dwcfix.py fix 49968750 >/dev/null;; esac
 case $t in d|e) python3 -I -c "import mmap,os,ctypes; m=mmap.mmap(os.open('/dev/mem',os.O_RDWR|os.O_SYNC),65536,offset=0x13200000); r=ctypes.c_uint32.from_buffer(m,0xc200); r.value=r.value&~(1<<6)";; esac
 sleep 4; r=$(python3 -I /run/dwcfix.py read); echo device > $M; sleep 1.5; echo "$t: $r halt failed: $(dmesg | tail -n +$((n+1)) | grep -c 'Host halt failed')"; done
