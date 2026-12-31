# cmpcmu.py STOCK_LOG OUR_LOG CMUCAL_SFR_C: clock unit registers (A50CMU lines) that differ right before the sleep, with their names; last dump of each log
import re,sys
def rd(p):
    r={}
    for l in open(p,errors='replace'):
        m=re.search(r'A50CMU (\w+)( .*)',l)
        if m:
            for k,v in re.findall(r' ([0-9a-f]{4})=([0-9a-f]{8})',m[2]): r[(m[1],k)]=v
    return r
a,b=rd(sys.argv[1]),rd(sys.argv[2]); n={}
for m in re.finditer(r'SFR\(\s*(\w+),\s*0x([0-9a-fA-F]+),\s*([A-Z0-9_]+)\)',open(sys.argv[3]).read()): n[(m[3].lower(),'%04x'%int(m[2],16))]=m[1]
print('stock',len(a),'ours',len(b)); d=[k for k in sorted(set(a)|set(b)) if a.get(k)!=b.get(k)]
print('different',len(d))
for k in d: print('%-6s %s stock %s ours %s  %s'%(k[0],k[1],a.get(k,'-'),b.get(k,'-'),n.get(k,'')))
