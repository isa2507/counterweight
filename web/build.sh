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
elif [ "$1" = weight ]; then export OUT=build/weight SCENE=res://weight/main.tscn TITLE="COUNTERWEIGHT" ABOUT="Восемь бойцов, у каждого своё ядро на цепи. Раскрути, прицелься и брось, увернись рывком или сбей чужое ядро, собери усиления и перековку и останься последним: в финале края арены рушатся. Пять лиг, пять арен, отдельная лига дуэлей один на один и режим «Выбей с арены». Одиночная игра против ботов."
else export OUT=build/web SCENE=res://game/main.tscn TITLE="Импульс: прототип" ABOUT="Играбельный прототип мобильной арены «Импульс»: четыре героя на парящем острове ставят электрические катушки, волна тока выбрасывает соперников в пропасть. Матч против трёх ботов, стик слева и кнопка справа, яркая мультяшная 3D-графика. Жанр: арена на выживание, похоже на Bomberman с отталкиванием."; fi
rm -rf $OUT && mkdir -p $OUT
touch build/.gdignore      # чтобы движок не считал сборки частью проекта и не клал туда .import
export_cmd=(godot --headless --export-release Web "$OUT/index.html")
if command -v timeout >/dev/null 2>&1; then
    timeout 100 "${export_cmd[@]}" </dev/null
else
    "${export_cmd[@]}" </dev/null
fi
for file in index.html index.js index.wasm; do
    [ -s "$OUT/$file" ] || { echo "Не создан $OUT/$file" >&2; exit 1; }
done
rm -f $OUT/*.png $OUT/*.pck $OUT/*.import
PICS=assets/tex/*.png; [ "$1" = fight ] && PICS="assets/fight/*.webp assets/fight/shapes.json assets/tex/face_*.png"
[ "$1" = weight ] && PICS="assets/weight/*.webp assets/weight/*.wav assets/weight/menu/*.ttf assets/weight/rich/*.webp assets/weight/poster/*.webp assets/weight/tune/*.ogg"
[ "$1" = weight ] && cp art/weight/thumb.jpg art/weight/splash.jpg $OUT/
# На macOS у cp нет --parents. Для каждого файла сохраняем путь внутри assets/.
for asset in assets/Rubik.ttf assets/sfx/*.wav $PICS; do
    mkdir -p "$OUT/${asset%/*}"
    cp "$asset" "$OUT/$asset"
done
[ "$1" = weight ] && rm -f $OUT/assets/weight/music_* $OUT/assets/weight/cover.webp
python3 - <<'P'
import base64, glob, json, os, re, struct
out = os.environ['OUT']
fs = ['project.godot', '.godot/global_script_class_cache.cfg', *glob.glob('core/*.gd'), *glob.glob('game/*.gd'), *glob.glob('game/*.tscn'), *glob.glob('game/shaders/*.gdshader'), *glob.glob('demo/*.gd'), *glob.glob('demo/*.tscn'), *glob.glob('fight/*.gd'), *glob.glob('fight/*.tscn'), *glob.glob('fight/shaders/*.gdshader'), *glob.glob('weight/*.gd'), *glob.glob('weight/*.tscn'), *glob.glob('weight/*.gdshader')]
texts = {f: open(f).read() for f in fs}
texts['project.godot'] = re.sub(r'run/main_scene=".*"', f'run/main_scene="{os.environ["SCENE"]}"', texts['project.godot'])
if out.endswith('weight'):
    texts['project.godot'] = re.sub(r'config/icon=.*\n', '', texts['project.godot'])      # значок нужен только программам
    texts['project.godot'] = re.sub(r'boot_splash/bg_color=.*', 'boot_splash/bg_color=Color(0.055, 0.047, 0.043, 1)', texts['project.godot'])
def bare(t):      # в браузере код виден всем: пояснения и черновики наружу не отдаём
    o, i, n = [], 0, len(t)
    while i < n:
        c = t[i]
        if c in '"\'':
            q = t[i:i + 3] if t[i:i + 3] in ('"""', "\'\'\'") else c
            k = i + len(q)
            while t[k:k + len(q)] != q: k += 2 if t[k] == '\\' else 1
            o.append(t[i:k + len(q)]); i = k + len(q)
        elif c == '#':
            while i < n and t[i] != '\n': i += 1
        else: o.append(c); i += 1
    return re.sub(r'\n\s*\n+', '\n', re.sub(r'[ \t]+\n', '\n', ''.join(o)))
if out.endswith('weight'):
    texts = {f: bare(t) if f.endswith('.gd') else t for f, t in texts.items() if f == 'game/assets.gd' or not f.startswith(('demo/', 'fight/', 'game/'))}
    cache = '.godot/global_script_class_cache.cfg'
    texts[cache] = re.sub(r'\{[^{}]*"path": "res://(?:demo|fight|game)/(?!assets\.gd)[^{}]*\}(?:, )?', '', texts[cache])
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
if weight:
    # Звук движка: на каждый звучащий звук он сотни раз в секунду пишет в главный поток, на каком месте тот играет,
    # и строит по 11 узлов. Позицию игра не спрашивает, громкость у левого и правого уха одна: оставляем источник и громкость.
    j = open('index.js').read()
    def swap(a, b):
        global j
        assert j.count(a) == 1, 'движок изменился, проверь правку звука: ' + a[:60]
        j = j.replace(a, b)
    swap('if(audioPositionWorkletPromise){audioPositionWorkletPromise.then(attachWorklet)', 'if(false){audioPositionWorkletPromise.then(attachWorklet)')
    swap('let audioPositionWorkletPromise=ctx.audioWorklet?ctx.audioWorklet.addModule(positionWorkletPath):null;', 'let audioPositionWorkletPromise=null;')
    b, e = j.index('function createVolumeMixer(bus){'), j.index('function createStream(streamId,sourceBuffer')
    j = j[:b] + 'function createVolumeMixer(bus){const g=ctx.createGain();g.connect(getBus(bus).getInputNode());return{getInputNode:()=>g,getOutputNode:()=>g,setVolume(v){g.gain.value=Math.max(v[0]||0,v[1]||0)},clear(){g.disconnect()}}}' + j[e:]
    open('index.js', 'w').write(j)
h = open('index.html').read()
bins = ['assets/Rubik.ttf', *sorted(glob.glob('assets/sfx/*.wav')), *sorted(glob.glob('assets/tex/*.png')), *sorted(glob.glob('assets/models/*.json')), *sorted(glob.glob('assets/fight/*')), *sorted(f for f in glob.glob('assets/weight/**', recursive=True) if os.path.isfile(f))]
if weight:      # мелкие звуки одним файлом: сотня запросов превращается в один
    wav = sorted(glob.glob('assets/weight/*.wav') + glob.glob('assets/sfx/*.wav'))
    json.dump([[f, base64.b64encode(open(f, 'rb').read()).decode()] for f in wav], open('sounds.json', 'w'), indent=0)
    for f in wav: os.remove(f)
    bins = [f for f in bins if f not in wav]
for f in glob.glob('assets/weight/tune/*.ogg'):
    json.dump([base64.b64encode(open(f, 'rb').read()).decode()], open(f[:-3] + 'json', 'w')); os.remove(f)
if weight:
    who = re.findall(r'"file": "(\w+)"', (open('../../weight/heroes.gd', encoding='utf-8').read()))
    h = h.replace('/*HEROES*/[]/**/', json.dumps(who))
h = h.replace('/*WASM*/0/**/', str(os.path.getsize('index.wasm'))).replace('/*FILES*/[]/**/', json.dumps(bins)).replace('/*TITLE*/', os.environ['TITLE']).replace('/*ABOUT*/', os.environ['ABOUT'])
# Веб-заставка COUNTERWEIGHT
if weight:
    from pathlib import Path
    root = Path('../..')
    read = lambda name: (root / name).read_text(encoding='utf-8')
    body = read('web/weight-load.html').replace('{{CW_TITLE}}', read('art/weight/title.svg'))
    css = read('web/weight-load.css')
    start = h.index('<!--CW_LOAD_BEGIN-->')
    end = h.index('<!--CW_LOAD_END-->', start) + len('<!--CW_LOAD_END-->')
    h = h[:start] + body + h[end:]
    h = h.replace('</title>', '</title>\n<link rel="artifact-thumbnail" href="thumb.jpg">\n<link rel="preload" as="image" href="splash.jpg">', 1)
else:
    css = ''
h = h.replace('/*STYLE*/', css)
open('index.html', 'w').write(h)
P
find $OUT -type f | xargs du -ch | tail -1
