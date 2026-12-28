# sm5713 charger block 0x49: chg.py read | off (battery only) | on (saved value back)
import fcntl,os,sys,ctypes
fd=os.open('/dev/i2c-2',os.O_RDWR); fcntl.ioctl(fd,0x0706,0x49)
class D(ctypes.Union): _fields_=[('b',ctypes.c_uint8),('w',ctypes.c_uint16),('k',ctypes.c_uint8*34)]
class A(ctypes.Structure): _fields_=[('rw',ctypes.c_uint8),('cmd',ctypes.c_uint8),('size',ctypes.c_uint32),('data',ctypes.POINTER(D))]
def x(rw,r,v=0):
    d=D(); d.b=v; fcntl.ioctl(fd,0x0720,A(rw,r,2,ctypes.pointer(d))); return d.b
S='/run/chg14'; v=x(1,0x14); a=sys.argv[1]
if a=='off':
    if v&15: open(S,'w').write(str(v))
    x(0,0x14,v&0xf0)
elif a=='on' and os.path.exists(S): x(0,0x14,int(open(S).read()))
print('0x14: %02x -> %02x'%(v,x(1,0x14)),'status %02x %02x cntl1 %02x'%(x(1,0x0d),x(1,0x0e),x(1,0x13)))
