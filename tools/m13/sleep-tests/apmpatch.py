# apmpatch.py NAME...: TEST ONLY, changes single instructions of the APM firmware in its SRAM; a restart loads the firmware again.
# call: the APM log shows who called a plug-in (r6 -> lr at 0x37a2): 0xbcb7 light path, 0xbdff first and 0xbe49 second call of the deep path
# w1 w2 w3: the waits for the lock of the TOP PLLs (0x12100120, 140, 100) do not repeat; w4 w5: the MIF PLLs (0x10400120, 0x10500120),
# w6: 0x12100100 in the MIF part. mux: the deep path does not switch the APM's own clock to the oscillator (0x11800100 bit 4)
import mmap,os,struct,sys
P={'call':(0x37a2,0x0032,0x4672),'w1':(0xc6da,0xd0fc,0xbf00),'w2':(0xc6e6,0xd0fc,0xbf00),'w3':(0xc6f4,0xd0fb,0xbf00),  # beq -> nop
   'w4':(0xca1e,0xd0fc,0xbf00),'w5':(0xca2c,0xd0fb,0xbf00),'w6':(0xcaf4,0xd0fb,0xbf00),
   'mux':(0xbec8,0x438b,0xbf00)}
f=os.open('/dev/mem',os.O_RDWR|os.O_SYNC)
for name in sys.argv[1:]:
    a,old,new=P[name]; p=0x2039000+a; o=p&0xffc; sh=(p&2)*8
    m=mmap.mmap(f,4096,mmap.MAP_SHARED,mmap.PROT_READ|mmap.PROT_WRITE,offset=p&~0xfff)
    r=lambda: struct.unpack('<I',m[o:o+4])[0]
    w=r(); h=w>>sh&0xffff
    if h not in (old,new): sys.exit('APM patch %s: %#x holds %#x, not %#x: nothing changed'%(name,a,h,old))
    m[o:o+4]=struct.pack('<I',w&~(0xffff<<sh)|new<<sh); h=r()>>sh&0xffff
    print('APM patch %s: %#x %#x -> %#x %s'%(name,a,old,h,'ok' if h==new else 'FAILED'))
