# need.py журнал... : какие рисунки нужны в снятых кадрах -> задания для model.py
import sys,re,collections,os
W={}; J=collections.defaultdict(set)
for f in sys.argv[1:]:
    on=0; who=None
    for l in open(f,errors='ignore'):
        if l.startswith('WHO '): W.update((n.split(':')[1],int(n.split(':')[0])) for n in l.split()[1].split(','))
        if l.startswith('SHOT'): on=1
        elif l.startswith('END'): on=0
        elif on and l.startswith('NEED'):
            q=l.split()[1].removesuffix('_h').split('_')
            if q[0]=='b': J[('stoit','b_'+q[1],W[q[1]])].add(int(q[2]))
            else: J[(q[1],q[0],W[q[0]])].add(int(q[2]))
for (p,m,t),k in sorted(J.items()): print(p,m,'r2/%d-%s'%(t,m if m[:2]=='b_' else m+'_'+p),','.join(map(str,sorted(k))))
