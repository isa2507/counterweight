# dances.sh : вся съёмка танцев, восемь бойцов по восемь танцев. Готовое пропускает
cd "$(dirname "$0")"; for k in 0 1 2 3 4 5 6 7; do for w in ringer diver clock saw convict porc jester buoy; do echo $w $k; done; done | RES=560 CELL=420 SPP=5 xargs -P 4 -L1 bash dance.sh; echo готово
