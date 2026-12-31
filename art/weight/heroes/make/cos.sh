# cos.sh : быстрый взгляд на костюмы, как в игре и крупно
cd "$(dirname "$0")"; P=/opt/bl/v/bin/python; mkdir -p cos
one() { OMP_NUM_THREADS=1 POSE=stoit SPP=6 $P model.py $1 cos/$1 ${T:-6,18,2} </dev/null >log/cos_$1.txt 2>&1 || { tail -4 log/cos_$1.txt; return; }
 for t in $(echo ${T:-6,18,2}|tr , ' '); do $P port.py cos/$1_$t,348,cos/$1_$t.png; done; }
export -f one; export P T; echo ${*:-ringer diver clock saw convict porc jester buoy} | tr ' ' '\n' | xargs -P 4 -I{} bash -c 'one {}'
