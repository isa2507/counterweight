#!/bin/bash
# tools/lan_two.sh папка : две копии игры играют дуэль друг с другом по сети, кадры обеих сторон в папке
. "$(dirname "$0")/env.sh"; mkdir -p "$1"; D=$(cd "$1" && pwd)
for r in host join; do
  HOME=$W/h_$r XDG_DATA_HOME=$W/h_$r timeout 150 xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x720 -s "$PWD/tools/lan_two.gd" -- $r "$D" </dev/null > "$D/$r.txt" 2>&1 &
done; wait; grep -h "конец\|SCRIPT ERROR" "$D"/*.txt
