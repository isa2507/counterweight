#!/bin/bash
# Кадры и ролики теста.
# fight/shot.sh out.png 1280x720 <секунда> [--scene=N --clean --near=ш,в,x,y --skip=тик ...]  - кадр в любом размере
# fight/shot.sh out.mp4 1280x720 <от-до>   [...]                                              - ролик, всегда 1280x720
cd "$(dirname "$0")/.."; f=$1; r=$2; t=$3; shift 3; d=$(mktemp -d); a=${t%-*}; b=${t#*-}
go() { timeout ${LIMIT:-110} xvfb-run -a -s "-screen 0 2600x1700x24" godot --rendering-method gl_compatibility --audio-driver Dummy --fixed-fps 60 --resolution $r "$@" </dev/null > $d/log 2>&1; }
if [[ $f == *.png ]]; then go res://fight/main.tscn -- --shot=$f --at=$t "$@"; grep ЧИСЛА $d/log
else
	go --write-movie $d/m.avi --quit-after $(python3 -c "print(int($b*60)+2)") res://fight/main.tscn -- "$@"
	ffmpeg -loglevel error -y -ss $a -i $d/m.avi -c:v libx264 -crf 18 -pix_fmt yuv420p -c:a aac -movflags +faststart $f
fi
grep -iE 'error|at:|invalid' $d/log | grep -v -E "vsync|PagedAll|Dependency|SceneShader|ShaderGLES|leaked|Utilities|object.cpp|ObjectDB|at: cleanup|still in use|at: clear" | head -20
rm -rf $d
