"""M17.1: who holds the codec nodes, and processor time of media-hub, for SECONDS. Read-only."""
import os,sys,time,glob
end=time.monotonic()+float(sys.argv[1]); last={}; tick=os.sysconf("SC_CLK_TCK")
irq=lambda:next((sum(int(x) for x in l.split()[1:9]) for l in open("/proc/interrupts") if "12c30000" in l or "mfc" in l),0)
def up(): return float(open("/proc/uptime").read().split()[0])
i0=irq()
while time.monotonic()<end:
    now={}
    for p in filter(str.isdigit,os.listdir("/proc")):
        try:
            c=open(f"/proc/{p}/cmdline").read().replace("\0"," ")[:60]
            if "video" not in "".join(os.readlink(f) for f in glob.glob(f"/proc/{p}/fd/*") if os.path.islink(f)): continue
            for f in glob.glob(f"/proc/{p}/fd/*"):
                if os.readlink(f) in ("/dev/video0","/dev/video1"): now[p,c]=now.get((p,c),0)+1
        except OSError: pass
    i=irq()
    if now!=last or i!=i0:
        s=""
        for p,c in now:
            try: a=open(f"/proc/{p}/stat").read().rsplit(")",1)[1].split(); s+=f" cpu={ (int(a[11])+int(a[12]))/tick:.2f}s"
            except OSError: pass
        print(f"{up():.1f} holders={[(p,c,n) for (p,c),n in now.items()]} codec interrupts +{i-i0}{s}",flush=True)
    last,i0=now,i; time.sleep(1)
