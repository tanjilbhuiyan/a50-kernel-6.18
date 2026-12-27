# tdis.py FILE START END (hex): thumb disassembly with literal pool values
import sys,re,struct
D='/tmp/claude-1001/s/794689561103/scratchpad/pd/bl/'; n=sys.argv[1]; a,b=int(sys.argv[2],16),int(sys.argv[3],16)
d=open(D+n+'.bin','rb').read()
for l in open(D+n+'.dis'):
    m=re.match(r'\s*([0-9a-f]+):\s+(.*)',l)
    if not m or not a<=int(m[1],16)<=b: continue
    t=re.sub(r'\s+',' ',re.sub(r'<[^>]*>|@ imm.*','',m[2])).strip(); k=re.search(r'\[pc, .*@ (0x[0-9a-f]+)',t)
    if k:
        o=int(k[1],16); v=struct.unpack_from('<I',d,o)[0]; s=''
        if v<len(d)-4:
            z=re.match(rb'[ -~]{3,}',d[v:v+40]); s=(' "'+z[0].decode()+'"') if z else ' ->%08x'%struct.unpack_from('<I',d,v)[0]
        t+=' = %08x%s'%(v,s)
    print(m[1],t)
