import struct,sys
raw=open(sys.argv[1],'rb').read()
d=raw if len(raw)>73728 else b'\0'*0x3000+raw
f,r=struct.unpack_from('<I',d,0x7708)[0],struct.unpack_from('<I',d,0x770c)[0]
print('words 0x7700:',[hex(x) for x in struct.unpack_from('<4I',d,0x7700)],'front',f,'rear',r)
prev=None;n=0
for i in range(250):
    h,s,v=struct.unpack_from('<I8sI',d,0x7710+16*i)
    if not h and not v and not s.strip(b'\0'): continue
    t=''.join(chr(c) if 32<=c<127 else '.' for c in s)
    print('%3d%s id %x lvl %d idx %2d cnt %5d %-8s %08x'%(i,'<' if i==f else ' ',h>>28,h>>27&1,h>>22&31,h&0xffff,t,v)); n+=1
print('entries',n)
