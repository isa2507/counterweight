#!/bin/bash
# tests/look.sh файл.png образы|анимации|поворот [ШИРИНАxВЫСОТА]
cd "$(dirname "$0")/.."
timeout 50 xvfb-run -a -s "-screen 0 1600x1600x24" godot --rendering-method gl_compatibility --audio-driver Dummy --fixed-fps 60 --resolution ${3:-1400x640} -s tests/look.gd -- $1 $2 </dev/null 2>&1 | grep -iE 'error|  at:|assert' | grep -v -E "vsync|PagedAll|Dependency|SceneShader|ShaderGLES|leaked|Utilities" | head -20
