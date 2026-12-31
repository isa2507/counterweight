cd "$(dirname "$0")"; xargs -P 4 -L1 sh -c 'POSE=$0 timeout 100 /opt/bl/v/bin/python model.py $1 $2 $3 </dev/null 2>&1 | grep -A3 Error' < jobs.txt; /opt/bl/v/bin/python ink5.py ../bell/game/hero
