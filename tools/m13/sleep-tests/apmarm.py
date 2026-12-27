# apmarm.py on SECONDS | off: TEST ONLY, the APM watchdog (0x11830000) as a restart guard over a sleep. The firmware's own start and
# stop calls go to its empty function 0x45a0 meanwhile (two words of its data in SRAM; a restart loads the firmware again).
import mmap,os,struct,sys
f=os.open('/dev/mem',os.O_RDWR|os.O_SYNC)
M=lambda a: mmap.mmap(f,4096,mmap.MAP_SHARED,mmap.PROT_READ|mmap.PROT_WRITE,offset=a)
p=M(0x11860000); w=M(0x11830000); t=M(0x203f000)
r=lambda m,o: struct.unpack('<I',m[o:o+4])[0]
def s(m,o,v): m[o:o+4]=struct.pack('<I',v)
HZ=102400; st=(r(t,0x128),r(t,0x12c))
if sys.argv[1]=='on':
    n=int(float(sys.argv[2])*HZ)
    if st not in ((0x466d,0x46a5),(0x45a1,0x45a1)): sys.exit('APM guard: unknown firmware %x %x, not armed'%st)
    s(t,0x128,0x45a1); s(t,0x12c,0x45a1)
    if (r(t,0x128),r(t,0x12c))!=(0x45a1,0x45a1): sys.exit('APM guard: SRAM not writable, not armed')
    s(p,0x40c,r(p,0x40c)&~0x300000); s(w,4,n); s(w,8,n); s(w,0,0xe25)
    print('APM guard armed: %s s, con %#x count %d'%(sys.argv[2],r(w,0),r(w,8)),flush=True)
else:
    c=r(w,8); on=r(w,0)&0x20; s(w,0,0xe05); s(w,12,1); s(t,0x128,0x466d); s(t,0x12c,0x46a5); s(p,0x40c,r(p,0x40c)|0x300000)
    print('APM guard off: was %s, %.2f s left'%('running' if on else 'stopped',c/HZ),flush=True)
