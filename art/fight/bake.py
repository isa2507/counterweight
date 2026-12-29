"""Рендер предметов с игровой камеры по слоям. bake.py <номер потока> <всего потоков> [фильтр]
Кадры складываются в CACHE/bake, собирает их pack.py."""
import sys; sys.path.insert(0, __file__.rsplit('/', 1)[0])
from props import *
PX, SPX = 200, 96
OUT = CACHE + '/bake'; os.makedirs(OUT, exist_ok=True)
FIG = [f'{CACHE}/fig{i}.png' for i in range(3)]
# имя: (сборка, x0, y0, ширина, высота) - прямоугольник на экране в клетках относительно центра клетки
SPR = {}
for i in range(3):
    for d in (0, 1): SPR[f'floor{i}{d}'] = (lambda g=None, i=i, d=d: floor_tile(i, g, bool(d)), -0.52, -0.82, 1.04, 1.36)
for i in range(3): SPR[f'crate{i}'] = (lambda g=None, i=i: crate(i, FIG[i], bool(g)), -0.52, -0.52, 1.04, 1.44)
SPR['wall'] = (lambda g=None: insulator(), -0.54, -0.54, 1.08, 1.32)
SPR['coil'] = (lambda g=None: coil(bool(g)), -0.48, -0.42, 0.96, 1.24)
for i in range(3): SPR[f'item{i}'] = (lambda g=None, i=i: pickup(i), -0.38, -0.18, 0.76, 0.80)
SHADOW = (-0.80, -1.00, 2.20, 1.90)
MAT = ['coat', 'cloth', 'skin', 'hair', 'metal', 'leather', 'glass', 'rubber']

def lights_off():
    for o in list(bpy.data.objects):
        if o.type == 'LIGHT': bpy.data.objects.remove(o)
    bpy.context.scene.world.node_tree.nodes['Background'].inputs[1].default_value = 0.0

def frame(r, px): camera(r[0] + r[2] / 2, r[1] + r[3] / 2, r[2], r[3], px)

def sprite(name, kind):
    build, *r = SPR[name]; fresh(); studio()
    if kind == 'col':
        build()
        if name.startswith('floor'):                       # соседи только затеняют стыки
            for X, Y in ((-1, 0), (1, 0), (0, 1), (-1, 1), (1, 1)):
                obs = floor_tile(0, dark=True); move(obs, X, Y)
                for o in obs: o.visible_camera = False
        else:                                              # отсвет пола снизу
            g = block('ground', (6, 6, 0.1), (0, 0, -0.05), plain('g', '3a4468')); g.visible_camera = False
    elif kind in ('h', 'v', 'hot'):
        lights_off(); build(kind if kind != 'hot' else True)
    else:                                                  # вспышка сбоку у самого пола
        lights_off(); build(); x, y = {'L': (-1, 0), 'R': (1, 0), 'F': (0, -1)}[kind]
        area('flash', (x * 1.15, y * 1.15 * DEEP, 0.42), (0, 0, 0.30), (0.5, 0.5), 26)
    frame(r, PX); shoot(f'{OUT}/{name}_{kind}.png', 128 if kind == 'col' else 64)

def shadow(name):
    fresh(); studio(); SPR[name][0]()
    for o in bpy.data.objects:
        if o.type == 'MESH': o.visible_camera = False
    g = block('ground', (12, 12, 0.1), (0, 0, -0.05), plain('g', '808080')); g.is_shadow_catcher = True
    frame(SHADOW, SPX); shoot(f'{OUT}/{name}_shadow.png', 160)

def matcap(i, spec):
    """Шар из материала под тем же светом: по нему герой освещается в игре."""
    sc = fresh(); studio(); sc.view_settings.exposure = -1.0; k = MAT[i]; m = Mat(k)
    rough = dict(coat=0.42, cloth=0.9, skin=0.55, hair=0.42, metal=0.24, leather=0.48, glass=0.06, rubber=0.55)[k]; col = (0, 0, 0, 1) if spec else (0.8, 0.8, 0.8, 1)
    if k == 'metal': m.pbr((0, 0, 0, 1) if spec else (0.95, 0.95, 0.95, 1), rough, 0.0 if spec else 1.0, spec=0.0)
    else: m.pbr(col, rough, spec=(0.5 if spec else 0.0), coat={'coat': 0.35, 'glass': 1.0, 'hair': 0.2}.get(k, 0.0) * spec, coat_r=0.08, sss=0.0 if spec or k != 'skin' else 0.6, sheen=0.5 if k == 'cloth' and not spec else 0.0)
    b = turn('ball', [(max(1e-4, math.sin(math.pi * j / 48)), -math.cos(math.pi * j / 48)) for j in range(1, 48)], m.m, 96)
    if spec == 0:                                          # свет от пола и глубокая тень снизу
        g = block('ground', (14, 14, 0.1), (0, 0, -1.25), plain('g', '3a4468')); g.visible_camera = False
    camera(0, 0, 2.0, 2.0, 128); shoot(f'{OUT}/mat{i}_{"s" if spec else "d"}.png', 128)

JOBS = []
for n in SPR:
    JOBS.append((sprite, n, 'col'))
    if n.startswith('floor'): JOBS += [(sprite, n, 'h'), (sprite, n, 'v')] if n.endswith('0') else []
    elif not n.startswith('item'): JOBS += [(sprite, n, k) for k in 'LRF']
    if n.startswith('crate') or n == 'coil': JOBS.append((sprite, n, 'hot'))
for n in ('crate0', 'wall', 'coil', 'item0'): JOBS.append((shadow, n))
for i in range(8): JOBS += [(matcap, i, 0), (matcap, i, 1)]
if __name__ == '__main__':
    me, of = int(sys.argv[1]), int(sys.argv[2]); want = sys.argv[3] if len(sys.argv) > 3 else ''
    todo = [j for j in JOBS if want in f'{j[0].__name__} ' + ' '.join(map(str, j[1:]))]
    f0 = fresh
    def fresh():
        sc = f0(); sc.render.threads_mode = 'FIXED'; sc.render.threads = 1; return sc
    for j in todo[me::of]: j[0](*j[1:]); print('готово', *j[1:], flush=True)
