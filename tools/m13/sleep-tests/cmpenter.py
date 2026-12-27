import re,sys
def rd(p,tag,last=True):
    r={};runs=[];
    for l in open(p,errors='replace'):
        m=re.search(r'A50SLP (\w+) (.*)',l)
        if not m or m[1]!=tag: continue
        for k,v in re.findall(r'\b([0-9a-f]{4,8})=([0-9a-f]{8})',m[2]): r.setdefault(k,[]).append(v)
    return r
st=rd(sys.argv[1],'enter'); us=rd(sys.argv[2],sys.argv[3] if len(sys.argv)>3 else 'enter')
print('stock regs',len(st),'ours',len(us),'common',len(set(st)&set(us)))
for k in sorted(set(st)|set(us)):
    a=sorted(set(st.get(k,['-'])));b=sorted(set(us.get(k,['-'])))
    if set(a)!=set(b): print(k,'stock',','.join(a)[:60],' ours',','.join(b)[:60])
