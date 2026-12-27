# seq.py LOG: short list of the interrupts 16-23 of the APM (the power sequencer groups) and of the plug-in messages, with times in ms
import re,sys
prev=None;out=[]
E=[]
for l in open(sys.argv[1]):
    m=re.match(r'\s*(\d+)<?\s+id (\w+).*?cnt\s+(\d+) (\S+)\s+([0-9a-f]{8})',l)
    if m: E.append((int(m[1]),m[2],int(m[3]),m[4],int(m[5],16)))
name={0x100000:'MIF',0x800000:'SOC'}
last=None
for i,idd,c,t,v in E:
    if t.startswith('irq_num') and v>=0x10000: k=name.get(v,'irq%06x'%v)
    elif idd in '5' or t.startswith(('ipc_h','mif_up','mifuse','f_')): k=t.strip('.')+'=%x'%v
    else: continue
    d=0 if last is None else (c-last)%65536*256/24576.0
    last=c; out.append('%d:%s+%.1f'%(i,k,d))
print('sequencer events (log slot:event+ms):',' '.join(out) or 'none')
