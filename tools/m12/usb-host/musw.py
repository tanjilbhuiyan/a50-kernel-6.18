# musw.py usb|open|read : SM5713 data line switch (0x25 regs 0x06 and 0x68 bit 2), as stock com_to_usb()/com_to_open()
import fcntl,os,ctypes,sys
class D(ctypes.Union): _fields_=[('b',ctypes.c_uint8),('w',ctypes.c_uint16),('k',ctypes.c_uint8*34)]
class A(ctypes.Structure): _fields_=[('rw',ctypes.c_uint8),('cmd',ctypes.c_uint8),('size',ctypes.c_uint32),('data',ctypes.POINTER(D))]
fd=os.open('/dev/i2c-2',os.O_RDWR); fcntl.ioctl(fd,0x0706,0x25)
def x(rw,r,v=0):
    d=D(); d.b=v; fcntl.ioctl(fd,0x0720,A(rw,r,2,ctypes.pointer(d))); return d.b
b=(x(1,6),x(1,0x68))
if sys.argv[1]=='auto': x(0,6,0); x(0,0x68,x(1,0x68)&~4)
elif sys.argv[1]!='read': x(0,6,9 if sys.argv[1]=='usb' else 0); x(0,0x68,x(1,0x68)|4)
print('sw %02x cfg1 %02x -> sw %02x cfg1 %02x'%(b+(x(1,6),x(1,0x68))))
