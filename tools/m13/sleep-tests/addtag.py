# addtag.py NEW OLD "text": new image tag of the sleep series in build_rve.py, collect script and build script
import re,sys
N,O,text=sys.argv[1:4]; B='/home/bs01808/Development/RnD/ubuntu-touch/a50-kernel-6.18/'; SP='/tmp/claude-1001/s/794689561103/scratchpad/'
f=B+'tools/review/build_rve.py'; s=open(f).read()
def r(a,b,n=1):
    global s
    assert s.count(a)==n,(s.count(a),a); s=s.replace(a,b)
r('|'+O,'|%s|%s'%(O,N),2); r('["%s"])'%O,'["%s"], ["%s"])'%(O,N)); r('"%s"), ('%O,'"%s", "%s"), ('%(O,N))
m=re.search(r'((?:"rwm", )+"rwm")\)\)\)',s); r(m[0],m[1]+', "rwm")))')
s=s.replace('"%s"):'%O,'"%s", "%s"):'%(O,N)).replace('"%s") else'%O,'"%s", "%s") else'%(O,N))
m=re.search(r'\n%s: [^\n]*\n'%O,s); s=s.replace(m[0],m[0]+'%s: %s, %s.\n'%(N,O,text),1)
compile(s,f,'exec'); open(f,'w').write(s)
c=open(B+'tools/m12/collect_%s.sh'%O).read(); open(B+'tools/m12/collect_%s.sh'%N,'w').write(c.replace('M12'+O.upper(),'M12'+N.upper()).replace('# '+O,'# '+N))
L=[l for l in open(SP+'build_%s.sh'%O[2:]).read().split('\n') if l and not l.startswith('one ')]
open(SP+'build_%s.sh'%N[2:],'w').write('\n'.join(L)+'\none %s %s src/m13/sleep-kernel "%s: %s, %s"\n'%(N,O,N,O,text))
