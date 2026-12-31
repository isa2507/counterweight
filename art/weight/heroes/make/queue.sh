cd "$(dirname "$0")"
xargs -P 4 -L1 bash one.sh < order.txt > run30.txt 2>&1; echo done >> run30.txt
printf 'ringer diver\nclock saw\nconvict porc\njester buoy\nb_bell b_mine\nb_clock b_saw\nb_convict b_porc\nb_jester b_buoy\n' | xargs -P 4 -L1 bash big.sh > big30.txt 2>&1; echo done >> big30.txt
