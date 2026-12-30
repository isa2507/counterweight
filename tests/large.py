import sys, json, statistics as st
from collections import Counter
# large.py имя файлы...: сводка tests/large_soak.gd. "рядом" и "под ядром" - в радиусе 5 клеток
q = [json.loads(l[2:]) for f in sys.argv[2:] for l in open(f) if l.startswith('Д ')]
if not q: print(sys.argv[1], 'нет данных'); sys.exit()
T = sum(d['len'] for d in q); L = sum(d['life'] for d in q) * 4; s = lambda k: sum(d[k] for d in q); m = lambda k: st.median(d[k] for d in q) / 60
c = Counter(d['win'] for d in q)
print(f"{sys.argv[1]}: боёв {len(q)}, длина {m('len'):.0f} ({min(d['len'] for d in q)//60}-{max(d['len'] for d in q)//60}), 1-й удар {m('first'):.0f}, 1-й выбит {m('out1'):.0f}, двое {m('duel'):.0f}, тишина {m('quiet'):.0f}")
print(f"   на бойца в минуту: ударов {s('hits')*3600/L:.2f}, рывков {s('dash')*3600/L:.1f}; за бой: перековок {s('forge')/len(q):.1f}, усилений {s('pick')/len(q):.0f}, сшибок {s('clash')/len(q):.1f}, падений {s('fall')/len(q):.1f}, сундук открыт в {s('open')} из {len(q)}")
print(f"   рядом врагов {s('crowd')*4/L:.2f}, под ядром {400*s('near')/L:.1f}%, сразу под 2+ {400*s('near_max')/L:.1f}%; тик {s('us')/T/1000:.2f} мс, дольше 3 мс {1000*s('slow')/T:.1f} из 1000, худший {max(d['peak'] for d in q)/1000:.1f}")
print("   победы по местам", [c[i] for i in range(8)], "верх-низ", sum(c[i] for i in range(4)), "бока", sum(c[i] for i in range(4, 8)), "ничьи", c[-1])
