# M17.3: which V4L2 control numbers of the stock MFC encoder appear in Samsung's OMX library (enc.so + its llvm-objdump in dis.txt), and which of them
# mainline s5p_mfc_enc.c lacks. REPO and WORKDIR are placeholders; defs.h holds the V4L2_CID defines of the 4.14 headers. Vendor files stay out of git.
import re,struct,subprocess
S,L='REPO/src/samsung-a50-4.14-aa17rf2','REPO/src/m17/lts-kernel'
def cids(root,files,incs):
    names=sorted(set(re.findall(r'\bV4L2_CID_[A-Z0-9_]+',' '.join(open(root+'/'+f).read() for f in files))))
    src='#include <stdio.h>\n#include "defs.h"\n'+'int main(){\n'+''.join(f'#ifdef {n}\nprintf("%s %u\\n","{n}",(unsigned){n});\n#endif\n' for n in names)+'}'
    open('t.c','w').write(src); r=subprocess.run(['gcc','-w','-Iinc','-o','t','t.c'],capture_output=True,text=True)
    if r.returncode: print(r.stderr[:600]); return {},names
    d={}
    for l in subprocess.run(['./t'],capture_output=True,text=True).stdout.split('\n'):
        if l: n,v=l.split(); d[int(v)]=n
    return d,names
import os,glob; os.chdir('WORKDIR')
m='drivers/media/platform/exynos/mfc/'
st,_=cids(S,[m+'mfc_enc_v4l2.c',m+'mfc_enc_ctrl.c',m+'mfc_enc_internal.h'],[m+'exynos_mfc_media.h'])
ml='drivers/media/platform/samsung/s5p-mfc/s5p_mfc_enc.c'
mn=set(re.findall(r'\bV4L2_CID_[A-Z0-9_]+',open(L+'/'+ml).read()))
b=open('enc.so','rb').read(); used={}
lits={struct.unpack_from('<I',b,i)[0] for i in range(0,len(b)-3,2)}
def movpairs():
    out=set(); lo={}
    for i in range(0,len(b)-3,2):
        a,c=struct.unpack_from('<HH',b,i)
        op=a&0xfbf0
        if op in(0xf240,0xf2c0) and not c&0x8000:
            v=((a&15)<<12)|((a>>10&1)<<11)|((c>>12&7)<<8)|(c&255); rd=c>>8&15
            if op==0xf240: lo[rd]=(i,v)
            elif rd in lo and i-lo[rd][0]<80: out.add(v<<16|lo[rd][1])
    return out
mv=set(); lo={}; vals={}
for ln in open('dis.txt'):
    m=re.search(r'\t(\w+)(?:\.w)?\s+(\w+), (?:(\w+), )?#(0x[0-9a-f]+|-?\d+)',ln)
    if ln.strip().endswith('>:'): lo={}
    if not m: continue
    op,rd,rn,im=m[1],m[2],m[3],int(m[4],0)
    if op=='movw': lo[rd]=im
    elif op=='movt' and rd in lo: lo[rd]=(im<<16)|(lo[rd]&0xffff); mv.add(lo[rd])
    elif op in('add','adds','addw') and lo.get(rn or rd,0)>0x90000: mv.add(lo[rn or rd]+im)
    elif op in('sub','subs','subw') and lo.get(rn or rd,0)>0x90000: mv.add(lo[rn or rd]-im)
print('stock encoder controls',len(st),'mainline encoder controls',len(mn))
u=[(v,n) for v,n in sorted(st.items()) if v in lits or v in mv]
print('used by the library',len(u)); miss=[n for v,n in u if n not in mn]; print('missing in mainline',len(miss)); print(*[n.replace('V4L2_CID_','') for n in miss])
