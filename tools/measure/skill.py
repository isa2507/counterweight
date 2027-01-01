import sys,json,collections as C
H=[];M=[]
for l in open(sys.argv[1]):
    if l[:2]=='H ': H.append(json.loads(l[2:]))
    if l[:2]=='M ': M.append(json.loads(l[2:]))
done={m['m'] for m in M}; H=[h for h in H if h['m'] in done]; n=len(M)
g=[p for m in M for p in m['good']]; b=[p for m in M for p in m['bad']]
G=len(M[0]["good"]); B=8-G
pair=sum((x<y)+.5*(x==y) for m in M for x in m['good'] for y in m['bad'])/max(1,G*B*n)
d=[sum(m['good'])/G-sum(m['bad'])/B for m in M]; se=(sum((x-sum(d)/n)**2 for x in d)/max(1,n-1)/n)**.5
print(f"боёв {n}, сек {sum(m['t'] for m in M)/n:.0f} | место: сильные {sum(g)/len(g):.2f} слабые {sum(b)/len(b):.2f}, разница {sum(d)/n:+.2f}±{se:.2f} | побед сильных {sum(p==1 for p in g)}/{n} | сильный пережил слабого {100*pair:.0f}%")
for w,name in((1,'сильный'),(0,'слабый')):
    h=[x for x in H if x['me']==w]; tot=sum(x['dmg'] for x in h); k=[x for x in h if x['dead']]
    src=C.Counter(('среда' if x['by']<0 or x['self'] else 'от сильного' if x['by'] else 'от слабого') for x in h for _ in range(x['dmg']))
    print(f"{name}: потерял {tot/n/(G if w else B):.1f} за бой |",dict(src),'| чем',dict(C.Counter(f"{x['how']}{x['pw']}" for x in h for _ in range(x['dmg'])).most_common(9)))
    print('   смерть:',dict(C.Counter(f"{x['how']}{x['pw']}" for x in k).most_common(9)),f"| добит третьим {sum(x['third'] for x in k)}/{len(k)}, рядом 2+ {sum(x['near']>1 for x in k)}, открыт {sum(x['open'] for x in k)}, с одного удара 4+ {sum(x['dmg']>=4 for x in k)}, в замахе {sum(x['grab'] for x in k)}, на цепи {sum(x['tied'] for x in k)}")
print('урон по минутам',[sum(x['dmg'] for x in H if x['min']==i) for i in range(6)],'нанёс: сильные %d слабые %d'%tuple(sum(x['dmg'] for x in H if x['by']==w and not x['self']) for w in(1,0)))
