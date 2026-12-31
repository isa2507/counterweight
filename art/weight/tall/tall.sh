#!/bin/bash
# tall.sh "часть часть ..." : снимки частей бойца со всех сторон, по две части сразу; готовое не переснимает
S=/tmp/claude-0/s/708568244548/scratchpad; cd $S/ob/print; mkdir -p $S/ob/t $S/ob/tl
printf '%s\n' $1 | xargs -P ${P:-2} -I{} sh -c "/opt/bl/v/bin/python tall.py {} $S/ob/t 150 > $S/ob/tl/{}.log 2>&1"
grep -h "Error\|Traceback" $S/ob/tl/*.log | sort | uniq -c | head; ls $S/ob/t/*.json | wc -l
