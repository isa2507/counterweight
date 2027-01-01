#!/bin/bash
# GD=play.gd RES=1280x720 tools/shot.sh папка имя … : кадры из игры. Что передать дальше, написано в начале каждого tools/cap/*.gd
. "$(dirname "$0")/env.sh"; mkdir -p "$1"; o=$(cd "$1" && pwd); n=$2; shift 2
HOME=$W/home_$n timeout 110 xvfb-run -a -s "-screen 0 ${RES:-1920x1080}x24" godot --rendering-method gl_compatibility --audio-driver Dummy --resolution ${RES:-1920x1080} --fixed-fps 60 -s "$ROOT/tools/cap/${GD:-stage.gd}" -- "$o" "$n" "$@" </dev/null > "$o/log_$n.txt" 2>&1
grep -E "SCRIPT ERROR|Parse|ERROR" -A2 "$o/log_$n.txt" | sort | uniq -c | sort -rn | head -8
