#!/bin/sh
# M14.4 CPU benchmark, identical on both kernels: pin openssl to one A73 core and sample that core's frequency
# during the run, so the result can be normalised by the achieved clock.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
CPU=${1:-7}
case "$(uname -r)" in 6.18*) K=6.18 ;; 4.14*) K=stock ;; *) K=other ;; esac
echo "BENCH kernel=$K uname=$(uname -r) cpu=$CPU"
cat "/sys/devices/system/cpu/cpu$CPU/cpufreq/scaling_available_frequencies" 2>/dev/null | head -1 | cut -c1-120
( sample() { while :; do cat "/sys/devices/system/cpu/cpu$CPU/cpufreq/scaling_cur_freq" 2>/dev/null >> /tmp/bench-freq.$K; sleep 0.2; done; }
  : > /tmp/bench-freq.$K; sample & sp=$!
  taskset -c "$CPU" openssl speed -seconds 5 -bytes 8192 sha256 2>/dev/null | tail -2
  kill "$sp" 2>/dev/null )
awk '{s+=$1; n++} END {if (n) printf "freq_mean_mhz=%.0f samples=%d\n", s/n/1000, n}' /tmp/bench-freq.$K
sort -n /tmp/bench-freq.$K | uniq -c | sort -rn | head -3
