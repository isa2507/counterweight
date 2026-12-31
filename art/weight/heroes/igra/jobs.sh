cd "$(dirname "$0")"
{ for j in derzhit:-23 stoit:60 beg:45 derzhit:20 udar:20 blok:120 beg:270; do p=${j%:*}; t=${j#*:}; echo "$p ringer $((90-t)) r/${p}_$t"; done
  [ "$1" = men ] || for k in $(seq 0 15); do echo "stoit b_bell $(python3 -c "print($k*22.5)") r/b_$k"; done; } | xargs -P 4 -L1 sh -c 'POSE=$0 timeout 90 /opt/bl/v/bin/python model.py $1 $2 $3 </dev/null 2>&1 | grep -A3 Error'
