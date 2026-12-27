import mmap,os,struct,collections
f=os.open("/dev/mem",os.O_RDONLY|os.O_SYNC); m=mmap.mmap(f,16384,mmap.MAP_SHARED,mmap.PROT_READ,offset=0xf9400000)
for p,n in enumerate(("before the call","entry reached","watchdog started","switch, count")):
    w=struct.unpack("<1024I",b"".join(m[p*4096+i:p*4096+i+4] for i in range(0,4096,4))); c=collections.Counter(w).most_common(3)
    print("%-17s"%n," ".join("%08x x%d"%x for x in c)," first two %08x %08x"%w[:2])
