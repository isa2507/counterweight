#!/bin/bash
# Веб-сборка в build/web: движок + исходные файлы игры в родных форматах.
set -e
cd "$(dirname "$0")/.."
rm -rf build/web && mkdir -p build/web
timeout 100 godot --headless --export-release Web build/web/index.html </dev/null 2>&1 | grep -iE 'error|fail' || true
rm -f build/web/*.png build/web/*.pck build/web/*.import
cp -r --parents assets/Rubik.ttf assets/sfx/*.wav build/web/
python3 - <<'P'
import glob, json, os
fs = ['project.godot', '.godot/global_script_class_cache.cfg', *glob.glob('core/*.gd'), *glob.glob('game/*.gd'), *glob.glob('game/*.tscn')]
json.dump({f: open(f).read() for f in fs}, open('build/web/game.json', 'w'), ensure_ascii=False, indent=0)
os.chdir('build/web')
h = open('index.html').read()
bins = ['assets/Rubik.ttf', *sorted(glob.glob('assets/sfx/*.wav'))]
h = h.replace('/*WASM*/0/**/', str(os.path.getsize('index.wasm'))).replace('/*FILES*/[]/**/', json.dumps(bins))
open('index.html', 'w').write(h)
P
find build/web -type f | xargs ls -la | awk '{print $5,$9}'
