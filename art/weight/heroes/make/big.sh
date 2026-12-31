# big.sh : портреты для меню, лица для значков, ядра для магазина
cd "$(dirname "$0")"; P=/opt/bl/v/bin/python
job() { [ -f big30/$1.ok ] && return; case $1 in b_*) EL=50 RES=900 W=2.2 ZM=.85 SPP=8 $P model.py $1 big30/$1 17;; *) EL=44 POSE=stoit RES=1500 W=3.8 ZM=1.5 SPP=8 $P model.py $1 big30/$1 5; EL=52 POSE=stoit RES=700 W=1.9 ZM=2.25 SPP=8 $P model.py $1 big30/f_$1 6;; esac </dev/null >log/big_$1.txt 2>&1 && touch big30/$1.ok; }
for w in $*; do job $w; done
