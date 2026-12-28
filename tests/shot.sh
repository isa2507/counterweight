#!/bin/bash
# Снимок игры: tests/shot.sh файл.png ШИРИНАxВЫСОТА [тик]   (без тика - меню)
cd "$(dirname "$0")/.."
timeout 50 xvfb-run -a -s "-screen 0 1600x1600x24" godot --rendering-method gl_compatibility --audio-driver Dummy --fixed-fps 60 --resolution $2 -- --shot=$1 ${3:+--at=$3} </dev/null 2>&1 | grep -iE 'error|at:' | grep -v -E "vsync|PagedAll|Dependency|SceneShader|ShaderGLES|leaked|Utilities|object.cpp" | head -20
