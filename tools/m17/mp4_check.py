# M17.3: check the boxes and picture intervals of an MP4 file, without decoding a picture. mp4_check.py FILE.mp4
import struct,sys
f=open(sys.argv[1],'rb'); d=f.read(); print('size',len(d))
C={b'moov',b'trak',b'mdia',b'minf',b'stbl'}
def walk(a,e,l):
    while a+8<=e:
        n,t=struct.unpack('>I4s',d[a:a+8]); h=8
        if n==1: n=struct.unpack('>Q',d[a+8:a+16])[0]; h=16
        if n<h: print(' '*l+'bad box',t,n,'at',a); return
        x=''
        if t==b'mdhd':
            v=d[a+8]; o=a+(20 if v==0 else 28); ts=struct.unpack('>I',d[o:o+4])[0]; du=struct.unpack('>I' if v==0 else '>Q',d[o+4:o+8+(4 if v else 0)])[0]; x='%.2f s'%(du/ts if ts else 0)
        if t==b'stsz': x='samples %d'%struct.unpack('>I',d[a+16:a+20])[0]
        if t==b'stsd': x=d[a+20:a+24].decode('latin1')+(' %dx%d'%struct.unpack('>HH',d[a+48:a+52]) if d[a+20:a+23]==b'avc' else '')
        if t in(b'ftyp',b'mdat',b'moov',b'trak',b'mdhd',b'stsz',b'stsd'): print(' '*l+t.decode(),n,x)
        if t in C: walk(a+h,a+n,l+1)
        a+=n
walk(0,len(d),0)
print("== intervals")
m=d.rfind(b'moov'); p=m
for name in('video','audio'):
    p=d.index(b'mdhd',p+1); ts=struct.unpack('>I',d[p+16:p+20])[0]; q=d.index(b'stts',p); n=struct.unpack('>I',d[q+8:q+12])[0]; r=[]
    for i in range(n): c,x=struct.unpack('>II',d[q+12+8*i:q+20+8*i]); r+=[x*1000/ts]*c
    h={}
    for x in r: h[round(x,0)]=h.get(round(x,0),0)+1
    print(name,len(r),'intervals ms:count',dict(sorted(h.items())),'first',[round(x) for x in r[:12]],'last',[round(x) for x in r[-6:]])
