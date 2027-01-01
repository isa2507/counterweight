#!/bin/bash
# measure.sh замер сколько_в_куске кусков [добавка после «от до»] : бои ботов, 4 куска сразу, итог в build/work/m_замер.txt
#   density 3 26      : видно ли врага, умение против места (бой на восьмерых), сводка density.py
#   mix 8 4 | sly 8 4 : какие удары и финты выигрывают дуэль, [боёв, побед, секунд]
#   descent 3 3 0.9   : кампания ботом с таким умением
#   ffa 3 4           : ход боя на восьмерых; вид первым: PRE=ffa35|ffa60|top|duel
. "$(dirname "$0")/env.sh"; k=$1; n=$2; c=$3; shift 3; rm -f "$W"/m_${k}_*.txt
seq 0 $n $((n*c-1)) | xargs -P 4 -I{} bash -c 'timeout 300 godot --headless -s "'"$ROOT"'/tools/measure/'$k'.gd" -- '"$PRE"' {} $(({}+'$n')) '"$*"' </dev/null 2>&1 | grep -A1 "^[A-Z] \|rror" > "'"$W"'/m_'$k'_{}.txt"'
cat "$W"/m_${k}_*.txt > "$W/m_$k.txt"; [ -f tools/measure/$k.py ] && python3 tools/measure/$k.py "$W/m_$k.txt" || cut -c1-400 "$W/m_$k.txt"
