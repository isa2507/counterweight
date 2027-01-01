# dance.sh кто танец [кадры] : снять и напечатать, кадры ложатся в dn/кто_танец_NN.png
cd "$(dirname "$0")"; mkdir -p dn log; export OMP_NUM_THREADS=1 RES=${RES:-640} W=4.7 EL=${EL:-40} ZM=1.50
python3 dance.py $1 dn/$1_$2 $2 ${@:3} </dev/null >log/$1_$2.txt 2>&1 || { echo "СБОЙ $1 $2"; tail -4 log/$1_$2.txt; exit 1; }
python3 danceink.py $(ls dn/$1_$2_*_c.png) >>log/$1_$2.txt 2>&1 || { echo "СБОЙ печати"; tail -4 log/$1_$2.txt; }
