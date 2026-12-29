"""Предметы образца v3. Каждая функция собирает предмет в начале координат и возвращает список объектов.
Логика мира: медь проводит ток, фарфоровый изолятор его держит, дерево разлетается."""
from kit import *

def nodes_vein(m, w, soft=0.0):
    """Маски медных жил по местным координатам плитки: вдоль X и вдоль Y."""
    tc = m.n('ShaderNodeTexCoord'); s = m.n('ShaderNodeSeparateXYZ'); m.l(tc.outputs['Object'], s.inputs[0])
    return s.outputs[0], m.math('DIVIDE', s.outputs[1], DEEP)

# ---------- пол ----------
VEIN = 0.024                       # полуширина жилы
def floor_tile(i, glow=None, dark=False):
    """Каменная плита с медной жилой крестом. В покое медь тёмная и не спорит с границами клеток.
    glow 'h' или 'v': светится только жила вдоль оси. dark: второй тон для шахматного порядка."""
    rng = random.Random(i * 7 + 1); obs = []
    def relief(m): return m.math('ADD', m.math('MULTIPLY', m.noise(m.coord((1, 1, 1), loc=m.seed()), 2.6, 4.0, 0.55, 0.5), 1.3), m.math('MULTIPLY', m.noise(m.coord((1, 1, 1), loc=m.seed()), 12.0, 3.0, 0.6), 0.28))
    st = Mat(f'stone{i}{dark}'); h = relief(st)
    tones = ('1c2136', '262d48', '35405f') if dark else ('232a42', '303957', '424e72')
    c = st.ramp(h, [(0.45, tones[0]), (0.80, tones[1]), (1.10, tones[2])])
    c = st.mix(st.math('MULTIPLY', st.edge(0.05, 5.0), 0.5), c, hexc('7383b8')); c = st.mix(st.ao(0.10, 0.25, 0.85), hexc('0b0d18'), c)
    stone = st.pbr(c, 0.60, normal=st.bump(h, 0.5, 0.035), spec=0.4); cu = copper('vein', patina=0.45, rough=0.42, dull=0.62)
    if glow:                                              # проход подсветки: ровный светлый камень, чтобы красить в игре
        g = Mat('g'); stone = g.pbr((0.62, 0.62, 0.62, 1), 0.55, normal=g.bump(relief(g), 0.5, 0.035)); cu = plain('dead', '303030')
    G = 0.016; T = 0.46; hx, hy = 0.5 - G, 0.5 * DEEP - G
    # плита цельная, по краю широкая фаска: граница клетки видна сильнее жилы
    chip = [rng.random() < 0.35 for _ in range(4)]; P = []
    for q, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
        if chip[q]:
            k = rng.uniform(0.05, 0.11); pts = [(sx * hx, sy * (hy - k * 1.3)), (sx * (hx - k * 0.55), sy * (hy - k * 0.6)), (sx * (hx - k), sy * hy)]
            P += pts if sx * sy > 0 else pts[::-1]
        else: P.append((sx * hx, sy * hy))
    k = len(P); v = [(x, y, -T) for x, y in P] + [(x, y, 0) for x, y in P]
    obs.append(mesh('slab', v, [tuple(range(k))[::-1], tuple(range(k, 2 * k))] + [(a, (a + 1) % k, k + (a + 1) % k, k + a) for a in range(k)], stone, True, 0.034, 3, 30))
    hot = emit('hot', power=14.0) if glow else None; z = -0.017
    obs.append(block('vx', (0.985, VEIN * 2, 0.05), (0, 0, z), hot if glow == 'h' else cu, 0.010)); obs.append(block('vy', (VEIN * 2, DEEP - 0.015, 0.05), (0, 0, z - 0.0006), hot if glow == 'v' else cu, 0.010))
    obs.append(turn('node', [(0.0, -0.05), (0.082, -0.05), (0.082, 0.006), (0.074, 0.014), (0.056, 0.014), (0.048, 0.004), (0.0, 0.004)], hot if glow else cu, 40))
    return obs

# ---------- ящик ----------
CR_W, CR_D, CR_H = 0.90, 0.90 * DEEP, 0.66
def crate(i=0, figure=None, glow=False):
    """Грузовой ящик: доски, железные углы, на крышке выжжен след разряда."""
    rng = random.Random(i + 11); obs = []; piece = []
    fig = bpy.data.images.load(figure) if figure else None
    _, wx = wood('wood_x', axis=0, figure=fig); _, wy = wood('wood_y', axis=1); _, wz = wood('wood_z', axis=2)
    _, dx = wood('dark_x', ('4d2114', '8c4320', 'b5662c', 'd48f47'), 0); _, dy = wood('dark_y', ('4d2114', '8c4320', 'b5662c', 'd48f47'), 1); _, dz = wood('dark_z', ('4d2114', '8c4320', 'b5662c', 'd48f47'), 2)
    fe = iron(); r = lambda a: rng.uniform(-a, a)
    if glow:
        g = Mat('burn'); im = g.n('ShaderNodeTexImage', extension='CLIP'); im.image = fig; g.l(g.n('ShaderNodeUVMap', uv_map='fig').outputs[0], im.inputs[0])
        wx = g.pbr((0.25, 0.25, 0.25, 1), 0.6, emit=im.outputs[0], power=2.2); wy = wz = dx = dy = dz = fe = plain('dead', '6a6a6a')
    w, d, h = CR_W, CR_D, CR_H; t = 0.075; b = 0.135
    def add(o, k): obs.append(o); piece.append(k)
    add(block('core', (w - 0.10, d - 0.10, h - 0.10), (0, 0, h / 2), plain('inside', '3a1a1c')), 0)
    n = 4; W = w - 2 * b + 0.03                                          # крышка: доски внутри рамы
    for k in range(n):
        q = (d - 2 * b * 1.1 + 0.04) / n; o = block('lid', (W, q - 0.016, t), (r(.004), -(d - 2 * b * 1.1 + 0.04) / 2 + q * (k + .5), h - t / 2 - 0.040 + r(.007)), wx, 0.012, (r(.8), r(.8), r(.6))); join_uv(o, size=0.80); add(o, 1 + k // 2)
    for s in (-1, 1):                                                   # рама крышки
        o = block('rail', (w, b * 1.1, t), (0, s * (d - b * 1.1) / 2, h - t / 2 + 0.004), dx, 0.018, (0, 0, r(.5))); add(o, 3 if s < 0 else 4)
        o = block('rail', (b, d - 2.2 * b, t), (s * (w - b) / 2, 0, h - t / 2 + 0.002), dy, 0.018, (0, 0, r(.4))); add(o, 5 if s < 0 else 6)
    m = 5                                                               # передняя стенка: вертикальные доски и распорка
    for k in range(m):
        q = (w - 0.02) / m; add(block('front', (q - 0.014, 0.07, h - 0.10), (-(w - 0.02) / 2 + q * (k + .5), -d / 2 + 0.050 + r(.005), h / 2 - 0.02), wz, 0.012, (0, r(.6), 0)), 7 if k < 2 else (8 if k < 4 else 9))
    add(block('beam', (w - 0.02, 0.06, 0.115), (0, -d / 2 + 0.012, 0.085), dx, 0.016, (0, r(.6), 0)), 10)
    for sx in (-1, 1):                                                  # кованые углы с заклёпками
        for sy in (-1, 1):
            x, y = sx * w / 2, sy * d / 2; e = 0.20; T = 0.018
            L = [(0, 0), (-sx * e, 0), (-sx * e, -sy * 0.10 * DEEP), (-sx * 0.10, -sy * 0.10 * DEEP), (-sx * 0.10, -sy * e * DEEP), (0, -sy * e * DEEP)]
            if sx * sy > 0: L = L[::-1]
            v = [(x + a + sx * T, y + c + sy * T, h - 0.01) for a, c in L] + [(x + a + sx * T, y + c + sy * T, h + 0.026) for a, c in L]
            f = [tuple(range(6))[::-1], tuple(range(6, 12))] + [(a, (a + 1) % 6, 6 + (a + 1) % 6, 6 + a) for a in range(6)]
            add(mesh('corner', v, f, fe, True, 0.010, 2, 30), (3 if sy < 0 else 4))
            for a, c in ((-sx * (e - 0.045), -sy * 0.05 * DEEP), (-sx * 0.05, -sy * (e - 0.045) * DEEP), (-sx * 0.045, -sy * 0.045 * DEEP)):
                add(turn('rivet', [(0.022, 0), (0.020, 0.012), (0.010, 0.019), (0, 0.020)], fe, 12, loc=(x + a + sx * T, y + c + sy * T, h + 0.024)), 3 if sy < 0 else 4)
        for z0, z1 in ((h - 0.20, h - 0.01), (0.0, 0.17)):               # на передней грани
            o = block('strap', (0.115, 0.03, z1 - z0), (sx * (w / 2 - 0.045), -d / 2 - 0.012, (z0 + z1) / 2), fe, 0.010); add(o, 3 if z0 > 0.2 else 10)
            add(turn('rivet', [(0.020, 0), (0.018, 0.010), (0.009, 0.016), (0, 0.017)], fe, 12, loc=(sx * (w / 2 - 0.045), -d / 2 - 0.026, (z0 + z1) / 2), rot=(90, 0, 0)), 3 if z0 > 0.2 else 10)
    for o, k in zip(obs, piece): o['piece'] = k
    return obs

# ---------- стена: фарфоровый изолятор ----------
def insulator(i=0):
    """Не проводит ток, поэтому волна об него гаснет. Глазурь, тяжёлые юбки, медная шапка."""
    por = glaze('porcelain', 'ab9a7e', '4e3344', 'd8c8a8', 0, 1, 0.07); band = glaze('cobalt', '1d479c', '0b1038', '4f82da', 0, 1, 0.07); cu = copper('cap', 0.30, 0.22); fe = iron('foot', '30354c', '8a96c0'); sc = (0.92, 0.92 * DEEP); obs = []
    def skirt(z, r, h, m, core):
        p = [(r * 0.80, z - 0.02), (r * 0.93, z - 0.022), (r * 0.985, z - 0.004), (r, z + 0.026), (r * 0.975, z + 0.055), (r * 0.92, z + 0.074), (core + 0.030, z + 0.100), (core + 0.004, z + 0.125), (core, z + h), (0, z + h)]
        obs.append(turn('skirt', p, m, 60, 3.6, sc))
    obs.append(turn('foot', [(0.47, 0.0), (0.485, 0.015), (0.485, 0.070), (0.46, 0.090), (0.30, 0.10), (0, 0.10)], fe, 60, 4.5, sc))
    skirt(0.150, 0.520, 0.22, por, 0.355); skirt(0.345, 0.425, 0.20, band, 0.275); skirt(0.520, 0.345, 0.19, por, 0.205)
    obs.append(turn('capr', [(0.19, 0.69), (0.205, 0.70), (0.205, 0.742), (0.190, 0.760), (0.130, 0.768), (0.115, 0.760), (0.100, 0.748), (0, 0.748)], cu, 44, 2.0, (1, DEEP)))
    obs.append(turn('nut', [(0.072, 0.745), (0.072, 0.795), (0.058, 0.812), (0, 0.815)], cu, 6, 2.0, (1, DEEP)))
    return obs

# ---------- катушка ----------
def coil(glow=False):
    """Разрядник: чугунное основание, медная обмотка, кольцевой электрод сверху."""
    fe = iron('base', '3b3f58', 'aab6dc', 0.30); cu = copper('wire', 0.0, 0.16); por = glaze('core', 'efe6d6', '7d6280', 'ffffff', 0, 1, 0.06); obs = []
    hot = emit('hot', power=1.0) if glow else None; dead = plain('dead', '6a6a6a') if glow else None
    M = lambda m: dead or m
    obs.append(turn('base', [(0.355, 0.0), (0.375, 0.018), (0.375, 0.060), (0.345, 0.090), (0.290, 0.098), (0.268, 0.115), (0.255, 0.175), (0, 0.175)], M(fe), 44, 2.6))
    for a in range(4):
        t = math.pi / 4 + a * math.pi / 2; obs.append(turn('lug', [(0.052, 0), (0.052, 0.085), (0.040, 0.100), (0, 0.103)], M(fe), 16, loc=(0.335 * math.cos(t), 0.335 * math.sin(t), 0)))
    obs.append(turn('lamp', [(0.300, 0.085), (0.352, 0.092), (0.358, 0.112), (0.345, 0.134), (0.300, 0.142), (0, 0.14)], hot or emit('lampoff', hexc('6a7290'), 0.12), 44))
    obs.append(turn('core', [(0.200, 0.13), (0.200, 0.16), (0.150, 0.18), (0.130, 0.50), (0.150, 0.52), (0.150, 0.55), (0.10, 0.57), (0, 0.57)], M(por), 36))
    N = 7                                                                 # витки
    pts = [(math.cos(a) * r, math.sin(a) * r, z) for a, r, z in ((2 * math.pi * k / 28, 0.215 - 0.055 * k / (28 * N), 0.200 + 0.300 * k / (28 * N)) for k in range(28 * N + 1))]
    obs.append(tube('wire', pts, 0.0255, M(cu), 8))
    R, r = 0.225, 0.088                                                  # тор-электрод
    tor = [(R + r * math.cos(2 * math.pi * k / 40) * 0 , 0, 0) for k in range(1)]
    pts = [(math.cos(2 * math.pi * k / 40) * R, math.sin(2 * math.pi * k / 40) * R, 0.66) for k in range(40)]
    obs.append(tube('torus', pts, r, M(copper('torus', 0.0, 0.10)), 18, True))
    obs.append(turn('plate', [(0.19, 0.648), (0.19, 0.672), (0, 0.680)], M(fe), 32))
    orb = Mat('orb'); lw = orb.n('ShaderNodeLayerWeight'); lw.inputs[0].default_value = 0.35
    c = orb.mix(lw.outputs[1], hexc('fff6d0'), hexc('8fa6d8')); obs.append(turn('orb', [(0.13 * math.sin(math.pi * k / 14), 0.745 - 0.13 * math.cos(math.pi * k / 14)) for k in range(1, 14)], hot or orb.pbr(c, 0.08, emit=c, power=0.12, coat=1.0, coat_r=0.03), 32))
    return obs

# ---------- усиления ----------
def pickup(kind):
    """Эмалевый жетон в медной оправе, наклонён к камере."""
    face = [('19b7c9', '0b4f7a', 'b6fbff'), ('ffb21e', '9a4a0c', 'fff0a8'), ('e5385a', '6e1440', 'ffc0c4')][kind]
    en = glaze('enamel', face[0], face[1], face[2], 0, 1, 0.06); cu = copper('rim', 0.0, 0.14); wh = glaze('sign', 'fff4dc', '9a7f90', 'ffffff', 0, 1, 0.08); obs = []
    obs.append(turn('disc', [(0.26, 0), (0.27, 0.02), (0.27, 0.075), (0.25, 0.095), (0, 0.105)], en, 44))
    obs.append(tube('rim', [(math.cos(2 * math.pi * k / 44) * 0.275, math.sin(2 * math.pi * k / 44) * 0.275, 0.05) for k in range(44)], 0.044, cu, 12, True))
    z = 0.115
    if kind == 0:                                       # скорость: двойная стрелка
        for s in (-0.075, 0.075):
            o = tube('v', [(s - 0.055, -0.115, z), (s + 0.055, 0, z), (s - 0.055, 0.115, z)], 0.030, wh, 10); obs.append(o)
    elif kind == 1:                                     # катушка: спираль
        obs.append(tube('s', [(math.cos(a) * (0.035 + 0.0215 * a), math.sin(a) * (0.035 + 0.0215 * a), z) for a in [k * 0.3 for k in range(24)]], 0.026, wh, 10))
    else:                                               # сила: подкова-магнит
        pts = [(-0.085, -0.115, z), (-0.095, -0.02, z)] + [(math.cos(a) * 0.095, 0.02 + math.sin(a) * 0.095, z) for a in [math.pi - k * math.pi / 10 for k in range(11)]] + [(0.095, -0.02, z), (0.085, -0.115, z)]
        obs.append(tube('m', pts, 0.036, wh, 10))
        for s in (-1, 1): obs.append(tube('tip', [(s * 0.0855, -0.122, z + .001), (s * 0.089, -0.078, z + .001)], 0.040, cu, 10))
    root = bpy.data.objects.new('root', None); bpy.context.scene.collection.objects.link(root)
    for o in obs: o.parent = root
    root.rotation_euler = (math.radians(52), 0, math.radians(0)); root.location = (0, 0, 0.36); bpy.context.view_layer.update(); return obs

def move(obs, x, y):
    done = set()
    for o in obs:
        r = o.parent or o
        if r.name in done: continue
        done.add(r.name); r.location.x += x; r.location.y += y * DEEP
