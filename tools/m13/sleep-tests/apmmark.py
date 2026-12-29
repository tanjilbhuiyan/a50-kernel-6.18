# apmmark.py load HEX | poke REG VALUE | arm | show: TEST ONLY, progress marks of a sleep in the clock chip, see apmmark.S
# load: writes the routine into unused memory of the APM and hooks it in, only if every place holds the expected instruction.
# poke: one write to a clock chip register 0x13-0x19 or 0x02. arm [restart]: clears the marks, sets mark 0; the APM restarts the phone after its report. show: the registers and their marks.
import mmap,os,struct,sys
N={0:'armed',1:'SoC state 2f',2:'SoC state 4f (down)',3:'SoC state 82 (up)',4:'SoC state 84 (up)',5:'SoC state other',8:'memory-up event',9:'memory-down event',
 10:'down plug-in called',11:'down plug-in back',12:'light up plug-in called',13:'light up plug-in back',14:'power chip call started',16:'power chip call 1 back',
 17:'power chip call 2 back',18:'deep up (4,2) called',19:'deep up (4,2) back',20:'deep up (4,3) called',24:'deep up (4,3) back',25:'power chip call 3 back',
 26:'CPU0 rang (ipc_h 80)',27:'CPU0 answered',32:'before PLL wait 1',33:'PLL 1 locked',34:'PLL 2 locked',35:'PLL 3 locked',40:'before memory PLLs',41:'memory PLLs locked',
 36:'report 0.2 s after the answer',42:'TOP 1848 bit 0 (boot firmware 1, kernel 0)',43:'TOP 1848 bit 4 (boot firmware 1, kernel 0)',
 44:'TOP 1850 bit 0 (boot firmware 0, kernel 1)',45:'TOP 1850 bit 1 (boot firmware 1, kernel 0)',46:'TOP 1048 bit 0 (boot firmware 1, kernel 0)',
 21:'TOP 1048 bit 1 (boot firmware 0, kernel 1)',48:'CMU_TOP read',49:'PERI 1818 bit 0 (boot firmware 0, kernel 1)',50:'PERI 800 bit 28 (always 1 unless reset)',
 51:'CMU_PERI read',28:'FSYS 100 switched',29:'FSYS 160 switched',30:'FSYS 800 set',52:'CMU_FSYS read',
 6:'small cluster: PLL stable',22:'small cluster: switch input from CMU_TOP',38:'PMU: CPU0 status bit 0',53:'small cluster: runs from the switch input',54:'small cluster read',
 37:'APM restarts the phone'}
BASE=0x9800; RM='/sys/kernel/debug/regmap/firmware:power-management:pmic-rtc/registers'
f=os.open('/dev/mem',os.O_RDWR|os.O_SYNC); m=mmap.mmap(f,0x12000,mmap.MAP_SHARED,mmap.PROT_READ|mmap.PROT_WRITE,offset=0x203c000)
def r(a): return struct.unpack('<I',m[a-0x3000:a-0x2ffc])[0]          # a = address of the APM
def w(a,v): m[a-0x3000:a-0x2ffc]=struct.pack('<I',v&0xffffffff)
def r2(a): return r(a) if a%4==0 else r(a-2)>>16|(r(a+2)&0xffff)<<16
def w2(a,v):
    if a%4==0: return w(a,v)
    w(a-2,r(a-2)&0xffff|(v&0xffff)<<16); w(a+2,r(a+2)&0xffff0000|v>>16)
def bl(a,t):
    o=(t&~1)-(a+4); s=o>>24&1; i1=o>>23&1; i2=o>>22&1
    return 0xf000|s<<10|o>>12&0x3ff|(0xd000|(1-(i1^s))<<13|(1-(i2^s))<<11|o>>1&0x7ff)<<16
def regs(): return {int(l[:2],16):int(l[4:6],16) for l in open(RM) if len(l)>5}
def poke(reg,v):
    assert reg==2 or (0x13<=reg<=0x19 and v<0x80)                    # bit 7 would switch the alarm on
    q=r(BASE+12); assert r(q)==0; w(q,0x200<<8|reg<<8|v); regs(); assert r(q)==0,'the APM did not take the request'
c=sys.argv[1]
if c=='load':
    b=bytes.fromhex(sys.argv[2]); b+=b'\0'*(-len(b)%4); n=struct.unpack('<I',b[:4])[0]
    H=[struct.unpack('<III',b[20+12*i:32+12*i]) for i in range(n)]; req=struct.unpack('<I',b[8:12])[0]
    if all(r2(a)==bl(a,t) for a,old,t in H): print('APM marks: %d hooks already in place'%n); sys.exit(0)
    if any(r(a) for a in range(BASE,BASE+len(b),4)): sys.exit('APM marks: memory not empty (loaded already?), nothing changed')
    for a,old,t in H+[(0x58c0,0x4cc4,0)]:
        if r2(a)!=old: sys.exit('APM marks: %#x holds %#x, not %#x, nothing changed'%(a,r2(a),old))
    for i in range(0,len(b),4): w(BASE+i,struct.unpack('<I',b[i:i+4])[0])
    if any(r(BASE+i)!=struct.unpack('<I',b[i:i+4])[0] for i in range(0,len(b),4)): sys.exit('APM marks: memory not writable')
    w(0x58c0,req&~1)
    if len(sys.argv)<4:
        for a,old,t in H: w2(a,bl(a,t))
    print('APM marks loaded: %d bytes, %d hooks'%(len(b),0 if len(sys.argv)>3 else n))
elif c=='poke': poke(int(sys.argv[2],0),int(sys.argv[3],0)); poke(2,0x10); print(' '.join('%02x'%regs()[i] for i in range(0x13,0x1a)))
elif c=='arm':
    w(r(BASE+16),int(sys.argv[2:]==['restart']))
    s=r(BASE+4); w(s,1); w(s+4,0)
    for i in range(0x13,0x1a): poke(i,int(i==0x13))
    poke(2,0x10); g=regs(); v=[g[i] for i in range(0x13,0x1a)]; print('marks armed:',' '.join('%02x'%x for x in v))
    if v!=[1,0,0,0,0,0,0]: sys.exit('marks not in place')
elif c=='show':
    g=regs(); v=[g[i] for i in range(0x13,0x1a)]; print('marks:',' '.join('%02x'%x for x in v))
    for k in range(56):
        if v[k//8]>>k%8&1: print('  %2d %s'%(k,N.get(k,'?')))
