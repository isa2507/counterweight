#!/bin/bash
# Все проверки «Противовеса» разом, по четыре: tests/run.sh            (около минуты)
# Только нужные:                               tests/run.sh pc_engine weight_ladder
# Каждая живёт в своей пустой папке: настоящие запись и настройки не трогает. Подробности - в папке, которую скажет в конце.
cd "$(dirname "$0")/.." || exit 1
command -v godot > /dev/null || { echo "нужен godot 4.8 в PATH"; exit 1; }
LOG=$(mktemp -d); export LOG
# имя:аргумент,аргумент - числа означают «с какого боя по какой», с 500-го идёт большое поле
ALL="weight_rules ring_rules large_rules giant_rules omen_rules trick_rules trick_new pc_engine pc_replay weight_same weight_home:--part=0 weight_home:--part=1 weight_home:--part=2
weight_drill:0,3 ring_drill:0,3 weight_hold:0,6 weight_hold:500,502 weight_hold:1000,1004 weight_hold:1500,1503 weight_hold:2000,2010 weight_hold:3000,3006 weight_hold:3500,3503
weight_monkey:0,6 weight_monkey:500,502 weight_monkey:1000,1005 weight_monkey:1500,1504 weight_monkey:2000,2030 weight_monkey:3000,3006 weight_monkey:3006,3011 weight_monkey:3500,3504
descent descent:0,5 descent:5,10
pc_input pc_view pc_bots pc_saves school practice weight_duels weight_ladder weight_touch weight_mouse newcomer tunes lan two_tricks dance"
one() {
  n=${1%%:*}; arg=""; [ "$1" != "$n" ] && arg=${1#*:} && arg=${arg//,/ }; id=${1//[:=,]/_}; t=$SECONDS
  HOME=$LOG/$id XDG_DATA_HOME=$LOG/$id timeout 170 godot --headless --fixed-fps 60 -s "tests/$n.gd" -- $arg "--fake={}" --feed= < /dev/null > "$LOG/$id.txt" 2>&1; rc=$?
  grep -qE "ИТОГ.*боёв 0 |боёв 0 нарушений" "$LOG/$id.txt" && rc=пусто      # запустилась, но ничего не проверила
  wrong=$(grep -cE "НЕТ |^FAIL|SCRIPT ERROR|Parse Error" "$LOG/$id.txt")
  if [ $rc = 0 ] && [ "$wrong" = 0 ]; then echo "да   $((SECONDS - t)) с  $n $arg"; else echo "НЕТ  $((SECONDS - t)) с  $n $arg: код $rc, плохих строк $wrong"; grep -E -m4 "НЕТ |^FAIL|SCRIPT ERROR|Parse Error" "$LOG/$id.txt" | sed 's/^/       /'; touch "$LOG/bad"; fi
}
export -f one
printf '%s\n' ${@:-$ALL} | xargs -P 4 -I{} bash -c 'one "$1"' _ {}
if [ -e "$LOG/bad" ]; then echo "Есть ошибки, подробности: $LOG"; exit 1; fi
rm -rf "$LOG"; echo "Всё прошло"
