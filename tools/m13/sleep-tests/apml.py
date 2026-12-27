# apml.py FILE [N]: decode the A50APML lines in ring order from the oldest entry
import sys,struct
rows={};hd=None
for l in open(sys.argv[1]):
    p=l.split()
    if p and p[0]=='mbox': print(l.strip()); continue
    if len(p)!=5: continue
    i=int(p[0],16); w=[int(x,16) for x in p[1:]]
    if i==0: hd=w
    else: rows[i-1]=w
print('header',[hex(x) for x in hd or []],'entries',len(rows))
rear=(hd or [0,0,0,0])[3]%250
order=[(rear+k)%250 for k in range(250)]
n=int(sys.argv[2]) if len(sys.argv)>2 else 40
out=[]
for i in order:
    if i not in rows: continue
    w=rows[i]; s=struct.pack('<2I',w[1],w[2]); t=''.join(chr(c) if 32<=c<127 else '.' for c in s)
    out.append('%3d id %x idx %2d cnt %5d %-8s %08x'%(i,w[0]>>28,w[0]>>22&31,w[0]&0xffff,t,w[3]))
print('\n'.join(out[-n:]))
