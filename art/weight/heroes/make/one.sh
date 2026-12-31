# one.sh кто поза : 24 поворота одной позы, снять и напечатать
cd "$(dirname "$0")"; P=/opt/bl/v/bin/python; n=$1; [ "$2" = x ] || n=$1_$2
[ -f out30/$n.ok ] && exit; T=$(seq -s, 0 23); [ -n "$TT" ] && T=$TT
RES=576 POSE=${2/x/stoit} OMP_NUM_THREADS=1 $P model.py $1 r2/$n $T </dev/null >log/$n.txt 2>&1 || { echo "СБОЙ $n"; exit; }
OMP_NUM_THREADS=1 $P ink.py out30 $(for t in ${T//,/ }; do echo r2/${n}_${t}_c.png; done) >>log/$n.txt 2>&1 && touch out30/$n.ok || echo "СБОЙ печати $n"
