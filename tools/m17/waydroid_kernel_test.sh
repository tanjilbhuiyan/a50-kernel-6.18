# M17.4: does the kernel have what Waydroid and Ubuntu Touch swap need? Runs in the emulator as the init script of the saved
# Ubuntu image (all writes thrown away), never on the phone: it powers the machine off at the end.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin HOME=/root
mount -t proc proc /proc; mount -t sysfs sys /sys; mount -t tmpfs tmp /run; mount -t tmpfs tmp /tmp; mount -t cgroup2 cg /sys/fs/cgroup; mkdir -p /dev/pts /dev/shm; mount -t devpts pts /dev/pts
say() { echo "WD $*"; }
t() { n=$1; shift; if o=$("$@" 2>&1); then say "PASS $n"; else say "FAIL $n: $(echo "$o" | tail -2 | tr '\n' ' ')"; fi; }
uname -r; ip link set lo up
for d in fuse uhid net/tun zram0; do [ -e /dev/$d ] && say "PASS /dev/$d" || say "FAIL /dev/$d"; done
R=$(readlink -m /etc/resolv.conf); mkdir -p "$(dirname "$R")"; echo "nameserver 127.0.0.1" > "$R"
S=/usr/lib/waydroid/data/scripts/waydroid-net.sh
t net-start $S start
ip -br addr show waydroid0 | sed 's/^/WD /'
iptables-legacy -t nat -S | grep -i masq | sed 's/^/WD /'; iptables-legacy -t mangle -S | grep CHECKSUM | sed 's/^/WD /'
t netns ip netns add t
t veth ip link add vA type veth peer name eth0 netns t
t bridge-port ip link set vA master waydroid0 up
ip -n t link set eth0 up; ip -n t addr add 192.168.240.50/24 dev eth0; sleep 2
t ping ip netns exec t ping -c 2 -W 2 192.168.240.1
pgrep -a dnsmasq | cut -c1-80 | sed 's/^/WD /'
which udhcpc dhcpcd busybox | sed 's/^/WD have /'
for T in filter nat mangle raw; do t ip6-$T ip6tables-legacy -t $T -L -n; done
t security iptables-legacy -t security -L -n
t bpf-match iptables-legacy -A OUTPUT -m bpf --bytecode '1,6 0 0 0' -j ACCEPT
t quota2-listed grep -q quota2 /proc/net/ip_tables_matches
t owner iptables-legacy -A OUTPUT -m owner --uid-owner 5 -j REJECT
t tun ip tuntap add dev tun5 mode tun
mkdir -p /tmp/a /tmp/b /tmp/w /tmp/m; echo x > /tmp/a/f
t overlay mount -t overlay overlay -o lowerdir=/tmp/a,upperdir=/tmp/b,workdir=/tmp/w /tmp/m
t overlay-write sh -c 'echo y > /tmp/m/f && grep -q y /tmp/b/f'
mkdir -p /tmp/bf; t binderfs mount -t binder binder /tmp/bf; ls /tmp/bf | tr '\n' ' ' | sed 's/^/WD /'; echo
if [ -e /sys/block/zram0 ]; then
 say "zram algorithms $(cat /sys/block/zram0/comp_algorithm)"
 t zram-size sh -c 'echo 600M > /sys/block/zram0/disksize'
 t zram-swap sh /usr/libexec/lxc-android-config/zram-swap
 sed 's/^/WD /' /proc/swaps
 mkdir /tmp/z; mount -t tmpfs -o size=1200M z /tmp/z
 echo +memory > /sys/fs/cgroup/cgroup.subtree_control; mkdir /sys/fs/cgroup/z; echo 250M > /sys/fs/cgroup/z/memory.max
 t zram-fill sh -c 'echo 0 > /sys/fs/cgroup/z/cgroup.procs; for i in 1 2 3 4; do seq 1 25000000 | head -c 130000000 > /tmp/z/$i & done; wait; for i in 1 2 3 4; do cmp /tmp/z/1 /tmp/z/$i || exit 1; done'
 say "zram used $(awk '{print int($1/1048576)" MB data in "int($3/1048576)" MB memory"}' /sys/block/zram0/mm_stat)"
fi
cat > /tmp/lxc.conf <<C
lxc.include = /usr/share/lxc/config/common.conf
lxc.net.0.type = veth
lxc.net.0.link = waydroid0
lxc.net.0.flags = up
lxc.net.0.ipv4.address = 192.168.240.60/24
lxc.cap.drop =
lxc.apparmor.profile = unconfined
C
mkdir -p /tmp/lx; t lxc timeout 40 lxc-execute -l DEBUG -o /tmp/lxc.log -P /tmp/lx -n w -f /tmp/lxc.conf -- /bin/sh -c 'ip -br addr show eth0; ping -c1 -W2 192.168.240.1'
grep -E 'ERROR|WARN' /tmp/lxc.log | cut -c1-220 | sed 's/^/WDL /'
t net-stop $S stop
say "faults $(dmesg | grep -c -E 'WARNING:|BUG|Unable to handle|INFO: (possible|suspicious)|Oops')"; dmesg | grep -E 'WARNING:|BUG|Unable to handle|INFO: (possible|suspicious)' | head -5
say DONE; sync; echo o > /proc/sysrq-trigger; sleep 5
