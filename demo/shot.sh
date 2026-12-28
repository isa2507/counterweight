#!/bin/bash
# Снимок образца: demo/shot.sh файл.png ШИРИНАxВЫСОТА [--at=тик --look=... --matchsize --ui]
cd "$(dirname "$0")/.."; f=$1; r=$2; shift 2
timeout 55 xvfb-run -a -s "-screen 0 2600x1700x24" godot --rendering-method gl_compatibility --audio-driver Dummy --fixed-fps 60 --resolution $r res://demo/style.tscn -- --shot=$f "$@" </dev/null 2>&1 | grep -iE 'error|at:|вызовов' | grep -v -E "vsync|PagedAll|Dependency|SceneShader|ShaderGLES|leaked|Utilities|object.cpp" | head -20
