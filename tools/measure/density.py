import sys,json,glob,statistics as T
D=[json.loads(l[2:]) for f in sys.argv[1:] for l in open(f) if l[0]=='M']
print('боёв',len(D))
for k in (.9,.35):
  d=[x for x in D if x['k']==k]
  if d: print(k,len(d),'места',sorted(x['place'] for x in d),'ср',T.mean(x['place'] for x in d),'попал',T.mean(x['by'] for x in d),'получил',T.mean(x['took'] for x in d),'пустой экран макс',T.median(x['empty'] for x in d))
for w in range(5):
  L=sum(x['live'][w] for x in D)
  if L: print('минута',w+1,'враг на экране %.0f%% рядом %.0f%% попаданий нанёс или получил в минуту %.2f'%(100*sum(x['see'][w] for x in D)/L,100*sum(x['near'][w] for x in D)/L,2*sum(x['hits'][w] for x in D)/(L/3600)))
