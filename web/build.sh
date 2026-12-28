#!/bin/bash
# Веб-сборка: движок + исходные файлы игры в родных форматах.
# web/build.sh        - игра в build/web
# web/build.sh demo   - образец стиля в build/demo
set -e
cd "$(dirname "$0")/.."
if [ "$1" = demo ]; then export OUT=build/demo SCENE=res://demo/style.tscn TITLE="Импульс: образец стиля" ABOUT="Играбельный образец новой графики мобильной арены «Импульс»: небольшой остров с ящиками, кустами в бочках, кристаллами и импульсной катушкой. Сверху кнопки гардероба (шапка, волосы, лицо, одежда, обувь, цвет) и крупный план героя, слева стик, справа кнопка установки катушки. Мультяшный стиль с тёмным контуром, вид сверху, жанр как у Bomberman."; else export OUT=build/web SCENE=res://game/main.tscn TITLE="Импульс: прототип" ABOUT="Играбельный прототип мобильной арены «Импульс»: четыре героя на парящем острове ставят электрические катушки, волна тока выбрасывает соперников в пропасть. Матч против трёх ботов, стик слева и кнопка справа, яркая мультяшная 3D-графика. Жанр: арена на выживание, похоже на Bomberman с отталкиванием."; fi
rm -rf $OUT && mkdir -p $OUT
timeout 100 godot --headless --export-release Web $OUT/index.html </dev/null 2>&1 | grep -iE 'error|fail' || true
rm -f $OUT/*.png $OUT/*.pck $OUT/*.import
cp -r --parents assets/Rubik.ttf assets/sfx/*.wav assets/tex/*.png $OUT/
python3 - <<'P'
import base64, glob, json, os, re, struct
out = os.environ['OUT']
fs = ['project.godot', '.godot/global_script_class_cache.cfg', *glob.glob('core/*.gd'), *glob.glob('game/*.gd'), *glob.glob('game/*.tscn'), *glob.glob('game/shaders/*.gdshader'), *glob.glob('demo/*.gd'), *glob.glob('demo/*.tscn')]
texts = {f: open(f).read() for f in fs}
texts['project.godot'] = re.sub(r'run/main_scene=".*"', f'run/main_scene="{os.environ["SCENE"]}"', texts['project.godot'])
json.dump(texts, open(f'{out}/game.json', 'w'), ensure_ascii=False, indent=0)
# модели: .glb хостинг не отдаёт, поэтому тот же glTF пишем текстом с вложенным буфером
os.makedirs(f'{out}/assets/models', exist_ok=True)
for f in glob.glob('assets/models/*.glb'):
    d = open(f, 'rb').read(); n = struct.unpack_from('<I', d, 12)[0]; g = json.loads(d[20:20 + n]); m = struct.unpack_from('<I', d, 20 + n)[0]
    g['buffers'][0]['uri'] = 'data:application/octet-stream;base64,' + base64.b64encode(d[28 + n:28 + n + m]).decode()
    json.dump(g, open(f'{out}/{f[:-4]}.json', 'w'), separators=(',', ':'))
os.chdir(out)
h = open('index.html').read()
bins = ['assets/Rubik.ttf', *sorted(glob.glob('assets/sfx/*.wav')), *sorted(glob.glob('assets/tex/*.png')), *sorted(glob.glob('assets/models/*.json'))]
h = h.replace('/*WASM*/0/**/', str(os.path.getsize('index.wasm'))).replace('/*FILES*/[]/**/', json.dumps(bins)).replace('/*TITLE*/', os.environ['TITLE']).replace('/*ABOUT*/', os.environ['ABOUT'])
open('index.html', 'w').write(h)
P
find $OUT -type f | xargs du -ch | tail -1
