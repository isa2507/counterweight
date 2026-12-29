#!/bin/bash
# Веб-сборка: движок + исходные файлы игры в родных форматах.
# web/build.sh        - игра в build/web
# web/build.sh demo   - образец стиля в build/demo
# web/build.sh fight  - тест боя и образец v3 в build/fight
# web/build.sh weight - прототип «Противовес» в build/weight
set -e
cd "$(dirname "$0")/.."
if [ "$1" = demo ]; then export OUT=build/demo SCENE=res://demo/style.tscn TITLE="Импульс: образец стиля" ABOUT="Играбельный образец новой графики мобильной арены «Импульс»: небольшой остров с ящиками, кустами в бочках, кристаллами и импульсной катушкой. Сверху кнопки гардероба (шапка, волосы, лицо, одежда, обувь, цвет) и крупный план героя, слева стик, справа кнопка установки катушки. Мультяшный стиль с тёмным контуром, вид сверху, жанр как у Bomberman."
elif [ "$1" = fight ]; then export OUT=build/fight SCENE=res://fight/main.tscn TITLE="Импульс: тест боя" ABOUT="Играбельный тест боевой системы мобильной арены «Импульс»: четыре игрока, одна арена. Катушка после задержки пускает волну тока по медным жилам пола в четыре стороны; чем ближе к катушке, тем дальше отбрасывает. Сверху кнопки показательных сцен: толчок, цепь, край, столкновение, удержание. Слева стик, справа кнопка катушки. Жанр: арена на выживание, похоже на Bomberman с отталкиванием."
elif [ "$1" = weight ]; then export OUT=build/weight SCENE=res://weight/main.tscn TITLE="Противовес" ABOUT="Играбельный прототип мобильной арены «Противовес» (проект «Импульс»): четыре бойца в кованой броне, вид строго сверху, бой до последнего против трёх ботов. Пять лиг с кубками по два ранга: восемь соперников с именами и своими повадками, реванш, трофейные шлемы, ядра и броня меняют только вид, прогресс сохраняется. Пять арен: литейная с котлами, котельная с паровыми решётками, цепной док со швартовыми тумбами, от которых ядро отскакивает с разгоном, цех, ледяная кузня, где скользят. Удар отбрасывает, боец проламывает собой ящики. Зажимаешь кнопку броска и тянешь туда, куда бить: ядро на цепи раскручивается до силы 1, 2 или 3. Пока оно лежит, нажатие рвёт его назад, кнопка «К ядру» подтягивает бойца. Отбор: трудный приём, перехват чужого ядра на лету. Стены между углами заперты до 0:40, на 1:10 в середину падает сундук, когда остались двое, начинается дуэль. Разминка из семи шагов. Стик слева, только горизонтально. Жанр: арена на выживание, как Bomberman."
else export OUT=build/web SCENE=res://game/main.tscn TITLE="Импульс: прототип" ABOUT="Играбельный прототип мобильной арены «Импульс»: четыре героя на парящем острове ставят электрические катушки, волна тока выбрасывает соперников в пропасть. Матч против трёх ботов, стик слева и кнопка справа, яркая мультяшная 3D-графика. Жанр: арена на выживание, похоже на Bomberman с отталкиванием."; fi
rm -rf $OUT && mkdir -p $OUT
timeout 100 godot --headless --export-release Web $OUT/index.html </dev/null 2>&1 | grep -iE 'error|fail' || true
rm -f $OUT/*.png $OUT/*.pck $OUT/*.import
PICS=assets/tex/*.png; [ "$1" = fight ] && PICS="assets/fight/*.webp assets/fight/shapes.json assets/tex/face_*.png"
[ "$1" = weight ] && PICS="assets/weight/*.webp assets/weight/*.wav"
[ "$1" = weight ] && cp art/weight/thumb.jpg art/weight/splash.jpg $OUT/
cp -r --parents assets/Rubik.ttf assets/sfx/*.wav $PICS $OUT/
python3 - <<'P'
import base64, glob, json, os, re, struct
out = os.environ['OUT']
fs = ['project.godot', '.godot/global_script_class_cache.cfg', *glob.glob('core/*.gd'), *glob.glob('game/*.gd'), *glob.glob('game/*.tscn'), *glob.glob('game/shaders/*.gdshader'), *glob.glob('demo/*.gd'), *glob.glob('demo/*.tscn'), *glob.glob('fight/*.gd'), *glob.glob('fight/*.tscn'), *glob.glob('fight/shaders/*.gdshader'), *glob.glob('weight/*.gd'), *glob.glob('weight/*.tscn')]
texts = {f: open(f).read() for f in fs}
texts['project.godot'] = re.sub(r'run/main_scene=".*"', f'run/main_scene="{os.environ["SCENE"]}"', texts['project.godot'])
json.dump(texts, open(f'{out}/game.json', 'w'), ensure_ascii=False, indent=0)
# модели: .glb хостинг не отдаёт, поэтому тот же glTF пишем текстом с вложенным буфером
fight = out.endswith('fight')
weight = out.endswith('weight')
if not fight and not weight: os.makedirs(f'{out}/assets/models', exist_ok=True)
for f in glob.glob('assets/fight/hero.glb' if fight else '-' if weight else 'assets/models/*.glb'):
    d = open(f, 'rb').read(); n = struct.unpack_from('<I', d, 12)[0]; g = json.loads(d[20:20 + n]); m = struct.unpack_from('<I', d, 20 + n)[0]
    g['buffers'][0]['uri'] = 'data:application/octet-stream;base64,' + base64.b64encode(d[28 + n:28 + n + m]).decode()
    json.dump(g, open(f'{out}/{f[:-4]}.json', 'w'), separators=(',', ':'))
os.chdir(out)
h = open('index.html').read()
bins = ['assets/Rubik.ttf', *sorted(glob.glob('assets/sfx/*.wav')), *sorted(glob.glob('assets/tex/*.png')), *sorted(glob.glob('assets/models/*.json')), *sorted(glob.glob('assets/fight/*')), *sorted(glob.glob('assets/weight/*'))]
h = h.replace('/*WASM*/0/**/', str(os.path.getsize('index.wasm'))).replace('/*FILES*/[]/**/', json.dumps(bins)).replace('/*TITLE*/', os.environ['TITLE']).replace('/*ABOUT*/', os.environ['ABOUT'])
if weight: h = h.replace('</title>', '</title>\n<link rel="artifact-thumbnail" href="thumb.jpg">', 1).replace('#8fdcf6', '#1a1719').replace('#241f47', '#efe6d8').replace('#fff6e6', '#2b2528').replace('#ffd23f', '#d8542f').replace('>Импульс<', '>Противовес<')
# заставка: слева сверху на картинке спокойное место под название и полосу
h = h.replace('/*STYLE*/', '''#load{place-content:start;justify-items:start;text-align:left;gap:12px;padding:max(20px,6vh) max(44px,6vw);color:#f5ebdc;background:#1a1719 url(splash.jpg) 50% 30%/cover;text-shadow:0 2px 6px #120c14}
@media (orientation:portrait){#load{background-position:22% 50%}}
''' if weight else '')
open('index.html', 'w').write(h)
P
find $OUT -type f | xargs du -ch | tail -1
