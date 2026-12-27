#!/usr/bin/env python3
# Kernel log of a camera session: does the measured brightness follow exposure time and gain? ae_check.py KERNEL.log
import re, sys, math
R=sys.argv[1]
dec={}; rows=[]
for l in open(R,errors='replace'):
    m=re.match(r'\[ *([\d.]+)\]',l); t=float(m[1]) if m else 0
    m=re.search(r'\]p[sml] LEI (\d+) e (\d+) a (\d+) d (\d+)',l)
    if m: dec[int(m[1])]=(int(m[2])/1000,int(m[3])/256,int(m[4])/256)
    m=re.search(r'\[(\d+)\]\(s(\d)\)imageBrightness12 (\d+) ImgBrMean14 (\d+) normBr (\d+) currentFrameLEI (\d+)',l)
    if m: rows.append((t,int(m[2]),int(m[1]),int(m[3]),int(m[4]),int(m[6]),dec.get(int(m[6]))))
print(len(rows),'frames'); prev=None
for s in (0,1):
    pts=[]
    for a,b in zip(rows,rows[1:]):
        if a[1]!=s or b[1]!=s or b[2]!=a[2]+1 or b[0]-a[0]>.3 or not a[6] or not b[6] or a[5]==b[5]: continue
        if min(a[3],b[3])<20 or max(a[3],b[3])>3500: continue
        de=math.log2(b[6][0]/a[6][0]); dg=math.log2(b[6][1]/a[6][1]); dd=math.log2(b[6][2]/a[6][2]); y=math.log2(b[3]/a[3]); y2=math.log2(b[4]/a[4])
        pts.append((b[0],de,dg,dd,y,y2))
    print('sensor',s,'steps',len(pts))
    for name,sel in (('exposure only',lambda p:abs(p[1])>.3 and abs(p[2])+abs(p[3])<.1),('analog gain only',lambda p:abs(p[2])>.12 and abs(p[1])+abs(p[3])<.05),('any, > 1 stop',lambda p:abs(p[1]+p[2]+p[3])>.9)):
        q=[p for p in pts if sel(p)]
        if q:
            sl=lambda k:sum((p[1]+p[2]+p[3])*p[k] for p in q)/sum((p[1]+p[2]+p[3])**2 for p in q)
            print(f'  {name}: {len(q)} steps, brightness12 follows {sl(4):.2f}, mean14 {sl(5):.2f} (1.00 = fully)')
    for p in sorted(pts,key=lambda p:-abs(p[1]+p[2]+p[3]))[:8]: print('    %.1fs exp %+.2f gain %+.2f dig %+.2f -> brightness12 %+.2f mean14 %+.2f stops'%p)
