# crashlog.py [LINES]: prints the kernel log which a50_diag saved in memory at the last crash (as root, after the restart; needs /dev/mem)
import mmap,os,struct,sys
HDR,LOG,SIZE=0xf9000000,0xf9010000,0x200000
f=os.open('/dev/mem',os.O_RDONLY|os.O_SYNC)
def rd(a,n):
    m=mmap.mmap(f,n,mmap.MAP_SHARED,mmap.PROT_READ,offset=a)
    return b''.join(m[i:i+8] for i in range(0,n,8))
p=struct.unpack_from('<I',rd(HDR,0x1000),0x200)[0]; d=rd(LOG,SIZE); o=p-LOG if LOG<=p<LOG+SIZE else 0
t=(d[o:]+d[:o]).replace(b'\0',b'').decode('utf-8','replace')
b=t.rfind('===== A50 6.18 DMESG BEGIN'); e=t.find('===== A50 6.18 DMESG END',b)
if b<0: sys.exit('no crash log in memory (pointer %#x)'%p)
n=int(sys.argv[1]) if len(sys.argv)>1 else 60
print('\n'.join(t[b:e if e>0 else None].splitlines()[-n:]))
