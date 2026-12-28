# dwcfix.py read|fix : GUSB2PHYCFG / GUCTL / GFLADJ of the USB controller
import mmap,os,sys,ctypes
fd=os.open('/dev/mem',os.O_RDWR|os.O_SYNC); m=mmap.mmap(fd,0x10000,offset=0x13200000)
def rd(o): return ctypes.c_uint32.from_buffer(m,o).value
def wr(o,v): ctypes.c_uint32.from_buffer(m,o).value=v
R={'GUSB2PHYCFG':0xc200,'GUCTL':0xc12c,'GFLADJ':0xc630}
p=lambda t: print(t,' '.join('%s=%08x'%(k,rd(o)) for k,o in R.items()))
p('now ')
if sys.argv[1]=='fix':
    rate=int(sys.argv[2]); per=10**9//rate
    wr(0xc200,rd(0xc200)&~(1<<30)); wr(0xc12c,(rd(0xc12c)&~(0x3ff<<22))|(per<<22))
    fladj=(125000*10**9)//(rate*per)-125000; dec=480000000//rate
    v=rd(0xc630)&~(0x3fff<<8)&~(0x7f<<24)&~(1<<31)
    wr(0xc630,v|(fladj<<8)|((dec>>1)<<24)|((dec&1)<<31)); p('then')
