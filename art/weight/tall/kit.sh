S=/tmp/claude-0/s/708568244548/scratchpad; cd $S/ob/print; export S
one() { [ -s $S/ob/tmp/k/$1_i.png ] && [ -z "$F" ] && return; timeout 200 /opt/bl/v/bin/python stand.py kit $1 $S/ob/tmp/k/$1 200 60 > $S/ob/tmp/k/$1.log 2>&1; }
export -f one; printf '%s\n' "$@" | xargs -P 2 -I{} bash -c 'one {}'; echo ок
