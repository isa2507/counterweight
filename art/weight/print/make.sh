#!/bin/bash
# Вся печатная графика «Противовеса» заново: art/weight/print/make.sh [men|small|arenas|epic|poster]; без слова - всё. Около 3 минут на 4 ядрах.
# Нужен python с bpy (Blender), numpy, scipy, pillow: PY=/путь/к/python. Снимки моделей складываются в PRINT_TMP (по умолчанию /tmp/print).
# 1) модели снимаются в Blender: snap.py (вещи арен и боец сверху), hero.py (боец для афиши)
# 2) снимки становятся оттиском: ink.py (бой, краски лиги) и engrave.py (гравюра афиши)
# 3) листы ложатся в assets/weight: sheets.py, parts.py (и weight/parts.gd), signs.py
cd "$(dirname "$0")" || exit 1
export PY=${PY:-python3} PRINT_TMP=${PRINT_TMP:-/tmp/print}
what=${1:-all}; mkdir -p "$PRINT_TMP"/{k,t,f,e}
snap() { xargs -P 4 -L1 sh -c '"$PY" snap.py "$0" "$1" "$PRINT_TMP/$2" 200 > "$PRINT_TMP/$2.log" 2>&1 || echo "не снялось: $2"'; }
if [ "$what" = all ] || [ "$what" = arenas ]; then
	grep -oE "^def (cop|dok|ceh|led|gor)_(block|a|b|iron|boiler|trap|hot|post|wall)\(" kit.py | sed -E 's/def (.*)\(/kit \1 k\/\1/' | snap
	for w in cop dok ceh led gor; do echo $w; done | xargs -P 4 -I{} "$PY" sheets.py {}
fi
if [ "$what" = all ] || [ "$what" = men ]; then
	{ echo "top torso,pads t/t_hero
top torso,padl t/t_hero2
top padl t/t_pad
top torso,apron,padl t/t_stoker
top torso,coils t/t_chainer
top torso,boiler,caps t/t_boiler
top torso,anvil t/t_smith
top arm t/t_arm
top tail t/t_tail"; for i in 0 1 2 3 4 5 6 7 8; do echo "top helm$i t/h$i"; done; for i in 0 1 2 3 4; do echo "ball $i t/b$i"; done; } | snap
	"$PY" sheets.py men
fi
if [ "$what" = all ] || [ "$what" = epic ]; then       # великан и вещи событий арен: модели в epic.py
	grep -oE "^def (gi|ep|tr)_[a-z0-9]+\(" epic.py | sed -E 's/def (.*)\(/epic \1 e\/\1/' | snap
	"$PY" sheets.py epic; "$PY" sheets.py trick
fi
if [ "$what" = all ] || [ "$what" = poster ]; then
	printf '%s\n' suit0 suit1 suit2 suit3 suit4 cloth helm0 helm1 helm2 helm3 helm4 helm5 helm6 helm7 helm8 ball0 ball1 ball2 ball3 ball4 chest0 chest1 | xargs -P 4 -I{} sh -c '"$PY" hero.py {} "$PRINT_TMP/f" 190 > "$PRINT_TMP/f/{}.log" 2>&1 || echo "не снялось: {}"'
	"$PY" parts.py "$PRINT_TMP/f"
fi
"$PY" signs.py; "$PY" icons.py; "$PY" smoke.py
# атлас мелочей печатается поверх основы: node art/weight/bake.js, затем это
[ "$what" = all ] && node ../bake.js
if [ "$what" = all ] || [ "$what" = small ]; then "$PY" sheets.py small; fi
