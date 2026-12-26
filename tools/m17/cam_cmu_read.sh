#!/bin/sh
# M17.2, phone, root, image rwf: read-only look at the CAM and ISP clock controllers. NOT part of any automatic run:
# a register that does not answer can freeze the phone (owner present, cable in).
#   cam_cmu_read.sh cam|isp     registers the kernel already read without trouble on rwg, plus the option register
#   cam_cmu_read.sh one ADDR    one address; "Bus error" means the bus refused it
# Every address is written to disk before it is read, so a freeze shows the last one.
L=/home/phablet/cam-cmu.log
rd() { echo "$(date +%T) $1" >> $L; sync; v=$(busybox devmem "$1" 32 2>&1) || v="REFUSED ($v)"; echo "$1 $v" | tee -a $L; }
on() { [ $(( $(busybox devmem "$1" 32) & $2 )) -eq $(( $2 )) ] || { echo "STOP: $1 not on"; exit 1; }; }	# PMU and CMU_TOP always answer
on 0x11864024 0xf; on 0x1210200c 0x200000
case "$1" in
cam) for o in 2000 2004 0100 0800 1800 2008 200c 2010 2014 2018 201c 2020 2024 2028 202c 2030 2034 2038 203c 2040 2044; do rd 0x1450$o; done;;
isp) on 0x11864084 0xf; on 0x12102064 0x200000
	for o in 2000 2004 0100 0120 0140 0800 1800 2008 200c 2010 2014 2018 201c 2020 2024 2028 202c 2030 2034; do rd 0x1470$o; done;;
one) rd "$2";;
*) echo "usage: $0 cam | isp | one ADDR"; exit 2;;
esac
