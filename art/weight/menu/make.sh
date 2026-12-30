#!/bin/bash
# Напечатать картинки меню заново: make.sh [вещь ...], без слов всё подряд. Нужны python с bpy, numpy, scipy и Pillow (PY=...).
# вещи: hero plate chain wheel0..9 ball0..4 slab0..7 duel0..4 dummy back. Каждая снимается дважды (сама и «по предметам»),
# paint.py превращает рендер в рисунок, pack.py складывает всё в assets/weight/menu.
cd "$(dirname "$0")"; export PY=${PY:-python3}; mkdir -p out
one() {
	n=$1; o=$PWD/out; l=$o/$n.log
	if [ $n = hero ]; then $PY body.py $o/r_hero.png 160 >$l 2>&1; $PY body.py $o/i_hero.png 160 id >>$l 2>&1; $PY paint.py $o/r_hero.png $o/i_hero.png $o/hero 1 hero >>$l 2>&1
	elif [ $n = back ]; then $PY things.py back $o/r_back.png 100 >$l 2>&1
	else $PY things.py $n $o/r_$n.png 133 >$l 2>&1; $PY things.py $n $o/i_$n.png 133 id >>$l 2>&1; $PY paint.py $o/r_$n.png $o/i_$n.png $o/q_$n .833 >>$l 2>&1; fi
	grep -A4 "Traceback\|Error" $l | head -5; echo "$n готово"
}
export -f one
what=("$@"); [ $# = 0 ] && what=(hero back plate chain dummy ball{0..4} slab{0..7} duel{0..4} wheel{0..9})
printf '%s\n' "${what[@]}" | xargs -P 3 -I{} bash -c 'one {}'
$PY pack.py
