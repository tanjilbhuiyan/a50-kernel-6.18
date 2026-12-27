# pad.py TARGET: moves the APM log position to TARGET..TARGET+15 with CPU speed changes (one change writes about 16 entries)
import mmap,os,struct,sys,time
t=int(sys.argv[1]); f=os.open('/dev/mem',os.O_RDONLY|os.O_SYNC)
m=mmap.mmap(f,0x1000,mmap.MAP_SHARED,mmap.PROT_READ,offset=0x2040000)
pos=lambda: struct.unpack('<I',m[0x70c:0x710])[0]
b='/sys/devices/system/cpu/cpufreq/'
for p in ('policy0','policy4'): open(b+p+'/scaling_governor','w').write('performance')
time.sleep(0.3); fr=sorted(map(int,open(b+'policy0/scaling_available_frequencies').read().split())); hi,lo=fr[-1],fr[-2]
s=pos(); n=0
while n<60 and (pos()-t)%250>15:
    open(b+'policy0/scaling_max_freq','w').write(str(lo if n%2==0 else hi)); n+=1; time.sleep(0.03)
print('log position %d -> %d after %d speed changes'%(s,pos(),n))
