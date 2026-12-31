# лица: старая и новая модель в одном повороте
S=/tmp/claude-0/s/708568244548/scratchpad
printf '%s\n' "diver 24" "ringer -24" "clock 20" "convict 22" "saw -24" > /tmp/claude-0/s/708568244548/scratchpad/top2/turn.txt
(for d in ${1:-top top2}; do while read n y; do echo "$d $n $y r/${n}_f"; done < $S/top2/turn.txt; done) | xargs -P 4 -L1 sh -c 'cd /tmp/claude-0/s/708568244548/scratchpad/$0 && /opt/bl/v/bin/python model.py $1 $2 $3 2>&1 | grep -A3 Error'
