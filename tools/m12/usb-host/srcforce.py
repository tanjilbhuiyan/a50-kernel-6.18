# reneg.py N: make the USB-C port reconnect N times; note the final roles and whether the phone was the source for a moment. Ends sink-only if the phone is not a device at the end.
import fcntl,os,sys,ctypes,time,glob
dev=os.path.basename(glob.glob('/sys/bus/i2c/devices/*-0033')[0]); fd=os.open('/dev/i2c-'+dev.split('-')[0],os.O_RDWR); fcntl.ioctl(fd,0x0706,0x33)
class D(ctypes.Union): _fields_=[('b',ctypes.c_uint8),('w',ctypes.c_uint16),('k',ctypes.c_uint8*34)]
class A(ctypes.Structure): _fields_=[('rw',ctypes.c_uint8),('cmd',ctypes.c_uint8),('size',ctypes.c_uint32),('data',ctypes.POINTER(D))]
def x(rw,r,v=0):
    d=D(); d.b=v; fcntl.ioctl(fd,0x0720,A(rw,r,2,ctypes.pointer(d))); return d.b
P=glob.glob('/sys/class/typec/port[0-9]')[0]; R=lambda f:open(f).read().strip()
V=[r for r in glob.glob('/sys/class/regulator/*') if R(r+'/name')=='usb-vbus'][0]
def st(): return '%s %s 5V=%s ac=%s usb=%s bat=%s udc=%s'%(R(P+'/power_role'),R(P+'/data_role'),R(V+'/state'),R('/sys/class/power_supply/ac/online'),R('/sys/class/power_supply/usb/online'),R('/sys/class/power_supply/battery/status'),R(glob.glob('/sys/class/udc/*/state')[0]))
o=open('/run/a50-src.txt','w',buffering=1); print('start',st(),file=o); good=src=0
for i in range(int(sys.argv[1])):
    x(0,0x29,0x88); x(0,0x2b,x(1,0x2b)|4); seen=[]; t=time.time()
    while time.time()-t<6:
        a=x(1,0x28)&7
        if not seen or seen[-1]!=a: seen.append(a)
        time.sleep(0.02)
    s=st(); ok='[sink]' in s and '[device]' in s and '5V=disabled' in s and s.endswith('configured'); good+=ok; src+=2 in seen
    print(i+1,'ok' if ok else 'BAD','states',seen,'' if ok else s,file=o)
print('good %d, was the source for a moment %d'%(good,src),st(),file=o)
if '[device]' not in st() or not st().endswith('configured'): x(0,0x29,0x84); x(0,0x2b,x(1,0x2b)|4); time.sleep(5); print('forced sink only:',st(),file=o)
print('END',file=o)
