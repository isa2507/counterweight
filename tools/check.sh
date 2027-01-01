#!/bin/bash
# check.sh [имена файлов weight без .gd] : быстрые ошибки разбора, пусто = чисто
. "$(dirname "$0")/env.sh"
chk() { timeout 60 godot --headless --check-only --script res://weight/$1.gd </dev/null 2>&1 | grep -A1 "SCRIPT ERROR" | paste - - - | grep "weight/$1.gd:[1-9]" | sed 's/SCRIPT ERROR: //' | cut -c1-220 | sort -u | head -12; }; export -f chk
echo ${*:-$(ls weight/*.gd | xargs -n1 basename | sed 's/\.gd$//')} | tr ' ' '\n' | xargs -P 4 -I{} bash -c 'chk {}'
