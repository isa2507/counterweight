#!/bin/bash
# setup.sh [build] [art] : подготовить чистый компьютер с Linux. Без слов: Godot и импорт. build: шаблоны Windows, macOS, сайта. art: Blender для персонажей.
set -e; . "$(dirname "$0")/env.sh"; G=https://github.com/godotengine/godot/releases/download/4.8-stable
if ! godot --version 2>/dev/null | grep -q "^4.8.stable"; then
  curl -fL --retry 4 -o "$W/godot.zip" $G/Godot_v4.8-stable_linux.x86_64.zip; mkdir -p /opt/godot; python3 -I -m zipfile -e "$W/godot.zip" /opt/godot
  chmod +x /opt/godot/Godot_v4.8-stable_linux.x86_64; ln -sf /opt/godot/Godot_v4.8-stable_linux.x86_64 /usr/local/bin/godot; rm "$W/godot.zip"
fi
which xvfb-run >/dev/null || apt-get install -y xvfb libgl1-mesa-dri
python3 -c "import PIL, numpy" 2>/dev/null || python3 -m pip install -q pillow numpy
python3 -c "import deflate" 2>/dev/null || python3 -m pip install -q deflate      # плотный архив Mac: pc/pack.py
[[ " $* " != *" build "* ]] || python3 tools/templates.py
[[ " $* " != *" art "* ]] || [ -x /opt/bl/v/bin/python ] || { python3 -m venv /opt/bl/v && /opt/bl/v/bin/pip install -q bpy==5.3.1 pillow numpy fonttools brotli; }
timeout 100 godot --headless --import </dev/null > "$W/import.txt" 2>&1 || true
godot --version; echo "готово"
