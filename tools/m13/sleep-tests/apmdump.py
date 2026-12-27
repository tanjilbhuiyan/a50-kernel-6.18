import mmap,os,struct,sys
f=os.open('/dev/mem',os.O_RDONLY|os.O_SYNC); m=mmap.mmap(f,0x12000,mmap.MAP_SHARED,mmap.PROT_READ,offset=0x203c000)
o=b''.join(struct.pack('<I',struct.unpack('<I',m[i:i+4])[0]) for i in range(0,0x12000,4))
sys.stdout.buffer.write(o)
