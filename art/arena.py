"""Арена «Грозовой остров»: клетки, скалы, изоляторы, катушка, декорации -> assets/models/arena.glb"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
import bpy, numpy as np, math
from clay import *
bpy.ops.wm.read_factory_settings(use_empty=True)
hx = lambda h: np.array([(int(h[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)])
def mixc(a, b, t): t = np.clip(t, 0, 1)[:, None]; return a * (1 - t) + b * t
def bands(x, stops):
    xs = [s[0] for s in stops]; cs = np.array([hx(s[1]) for s in stops]); return np.stack([np.interp(x, xs, cs[:, i]) for i in range(3)], 1)
SHADOW = V(0.42, 0.34, 0.56)
def paint(q, col, world, reach=0.2, power=1.0):
    """Роспись: базовый цвет × цветные тени × светлые рёбра."""
    q.shade(world, reach=reach, power=power); a = np.clip(q.ao, 0, 1)[:, None]; e = (q.curv * 2 - 1)[:, None]
    c = col(q) * (SHADOW + (1 - SHADOW) * a) * (1 + 0.28 * e); q.col = np.clip(c + np.maximum(e, 0) * 0.05, 0, 1); return q
flat = lambda h: (lambda q: np.tile(hx(h), (len(q.v), 1)))
R = 0.02 if '--quick' in sys.argv else 0.013

prebake()
# ---------- клетка острова ----------
# вершина плиты - трава со свисающим краем; низ - гранёная скала
def lip(p, seed):
    a = np.arctan2(p[:, 1], p[:, 0]); r = np.random.RandomState(seed); o = 0
    for n in (5, 9, 14): o = o + np.sin(a * n + r.uniform(0, 6.28)) / n ** 0.5
    return -0.165 - 0.042 * o
def grass(seed):
    b = box((0, 0, -0.10), (0.500, 0.500, 0.10), 0.055)
    b2 = box((0, 0, -0.16), (0.500, 0.500, 0.16), 0.055)
    return lambda p: -smin(-b2(p), -(lip(p, seed) - p[:, 2]) * 0.8, 0.03)
def rock(seed):
    r = np.random.RandomState(seed); ns, ds = [(0, 0, 1)], [-0.10]
    for i in range(9):
        a = (i + r.uniform(-0.25, 0.25)) / 9 * 6.283; ns.append((math.cos(a), math.sin(a), -r.uniform(0.18, 0.42))); ds.append(r.uniform(0.44, 0.50) + 0.02)
    for i in range(6):
        a = (i + r.uniform(-0.3, 0.3)) / 6 * 6.283; ns.append((math.cos(a) * 0.8, math.sin(a) * 0.8, -r.uniform(0.75, 1.0))); ds.append(r.uniform(0.86, 1.02))
    sq = box((0, 0, -0.7), (0.488, 0.488, 0.8), 0.04)
    return both(planes((0, 0, 0), ns, ds, 0.012), sq, 0.02)
def rock_col(q):
    z = q.v[:, 2] + 0.05 * noise(q.v, 0.9, 5); c = bands(z, [(-1.30, '6d5a9c'), (-0.85, '96608f'), (-0.50, 'd98068'), (-0.36, 'eeaa78'), (-0.28, 'd98a66'), (-0.10, 'f0b482')])
    return c * (1 + 0.10 * noise(q.v, 2.2, 8))[:, None]
def grass_col(q):
    c = mixc(np.tile(hx('45b98a'), (len(q.v), 1)), np.tile(hx('1f8577'), (len(q.v), 1)), (-0.03 - q.v[:, 2]) / 0.16)
    return mixc(c, np.tile(hx('8fe6a4'), (len(q.v), 1)), np.clip(q.curv * 2 - 1.1, 0, 1) * 0.6)
for i in range(3):
    g, k = grass(i + 3), rock(i + 11); w = union(g, k)
    build(f'top_{i}', [paint(Part(g, (-0.52, -0.52, -0.33), (0.52, 0.52, 0.02), 420, 0, R), grass_col, g)], True)
    build(f'rock_{i}', [paint(Part(k, (-0.52, -0.52, -1.40), (0.52, 0.52, -0.06), 260, 0, R * 1.3), rock_col, w, 0.3)], True)

# ---------- препятствия ----------
ceramic = [(0, 0.10), (0.300, 0.10), (0.300, 0.150), (0.400, 0.165), (0.418, 0.205), (0.365, 0.300), (0.250, 0.345), (0.235, 0.375), (0.345, 0.390), (0.360, 0.428), (0.310, 0.510), (0.205, 0.550), (0.195, 0.580),
           (0.285, 0.594), (0.298, 0.628), (0.250, 0.700), (0.150, 0.745), (0, 0.75)]
f_cer = lathe(ceramic, r=0.012)
f_base = lathe([(0, 0), (0.440, 0), (0.430, 0.075), (0.340, 0.115), (0, 0.12)], r=0.012)
f_cap = union(lathe([(0, 0.74), (0.165, 0.74), (0.160, 0.790), (0.075, 0.830), (0, 0.84)], r=0.010), ball((0, 0, 0.885), 0.078), k=0.02)
wire = union(*[path([(math.cos(a) * r, math.sin(a) * r, z) for a, r, z in [((i + j) / 14 * 6.283, 0.262 - (i + j) / 14 * 0.0, 0.352 + 0.0 * i) for j in range(2)]], [0.017, 0.017]) for i in range(14)])
wire2 = union(*[path([(math.cos((i + j) / 12 * 6.283) * 0.212, math.sin((i + j) / 12 * 6.283) * 0.212, 0.560) for j in range(2)], [0.015, 0.015]) for i in range(12)])
def cer_col(q):
    z = q.v[:, 2]; r = np.hypot(q.v[:, 0], q.v[:, 1]); c = np.tile(hx('fbeed6'), (len(z), 1))
    edge = np.maximum.reduce([np.exp(-((z - zz) / 0.028) ** 2) * (r > rr) for zz, rr in ((0.190, 0.36), (0.413, 0.31), (0.614, 0.25))]); return mixc(c, np.tile(hx('ff7a5c'), (len(z), 1)), edge * 1.6 - 0.2)
w = union(f_cer, f_base, f_cap, half((0, 0, 1), 0))
S1 = ((-0.46, -0.46, -0.02), (0.46, 0.46, 1.0))
copper = lambda q: bands(q.v[:, 2] * 0 + (q.curv - 0.5), [(-0.5, 'a4502e'), (0.0, 'e8904a'), (0.4, 'ffc27a')])
build('tower', [paint(Part(f_cer, *S1, 1100, 0, R), cer_col, w), paint(Part(f_base, *S1, 260, 0, R), flat('4a4680'), w), paint(Part(f_cap, *S1, 320, 1, R), copper, w), paint(Part(union(wire, wire2), *S1, 420, 1, 0.009), copper, w)], True)

def boulder(c, s, seed, n=13):
    r = np.random.RandomState(seed); ns = r.normal(size=(n, 3)); ns[:, 2] = np.abs(ns[:, 2]) * 0.8 + 0.05; ns = np.concatenate([ns, [(1, 0.1, 0.2), (-1, 0.1, 0.25), (0.1, 1, 0.2), (0, -1, 0.3)]])
    f = planes((0, 0, 0), ns, r.uniform(0.80, 1.0, len(ns)), 0.05); c = V(*c); s = V(*s); return lambda p: f((p - c) / s) * s.min()
f_b = union(boulder((-0.03, 0.05, 0.18), (0.37, 0.34, 0.48), 4), boulder((0.20, -0.20, 0.08), (0.23, 0.20, 0.25), 9), boulder((-0.25, -0.22, 0.05), (0.19, 0.17, 0.18), 21), k=0.02)
f_b = both(f_b, half((0, 0, -1), 0.02), 0.01)
crys = lambda c, h, w, rt, seed: (lambda p, f=planes((0, 0, 0), [(math.cos(i / 6 * 6.283 + seed), math.sin(i / 6 * 6.283 + seed), 0.0) for i in range(6)] + [(math.cos(i / 6 * 6.283 + seed) * 0.8, math.sin(i / 6 * 6.283 + seed) * 0.8, 0.62) for i in range(6)] + [(0, 0, -1)], [w] * 6 + [h * 0.60] * 6 + [0.1], 0.004): f((p - V(*c)) @ rt))
f_cr = union(crys((0.14, 0.12, 0.52), 0.40, 0.075, rot(y=22, x=-8), 0.2), crys((0.02, 0.20, 0.55), 0.32, 0.055, rot(y=-6, x=-20), 0.6), crys((0.26, 0.04, 0.42), 0.27, 0.05, rot(y=48), 0.1), crys((0.31, -0.20, 0.24), 0.20, 0.04, rot(y=34, x=22), 0.4))
def moss_col(q):
    c = bands(q.v[:, 2] + 0.05 * noise(q.v, 1.5, 3), [(0, '8a5a86'), (0.22, 'd08468'), (0.55, 'f0b482')]); m = np.clip((q.n[:, 2] - 0.55 + 0.35 * noise(q.v, 2.0, 6)) * 4, 0, 1)
    return mixc(c, np.tile(hx('4fc48f'), (len(m), 1)), m)
w = union(f_b, f_cr, half((0, 0, 1), 0))
S2 = ((-0.48, -0.48, -0.03), (0.52, 0.50, 1.02))
build('boulder', [paint(Part(f_b, *S2, 760, 0, R), moss_col, w), paint(Part(f_cr, *S2, 300, 2, 0.011), lambda q: bands(q.v[:, 2], [(0.2, '3f8fd8'), (0.55, '6fe0f5'), (0.9, 'e6ffff')]), w, 0.1, 0.5)], True)

# ---------- катушка (палитра: 0 - цвет игрока, 4 - медь, 8 - свечение) ----------
f_foot = union(lathe([(0, 0.02), (0.300, 0.02), (0.330, 0.055), (0.310, 0.110), (0.235, 0.150), (0, 0.155)], r=0.010), *[ell((math.cos(a) * 0.30, math.sin(a) * 0.30, 0.045), (0.085, 0.085, 0.045)) for a in (0.52, 2.62, 4.71)], k=0.05)
f_ring = torus((0, 0, 0.128), 0.262, 0.034)
f_core = lathe([(0, 0.14), (0.125, 0.14), (0.085, 0.45), (0, 0.45)], r=0.01)
hel = [(math.cos(i / 10 * 6.283) * (0.165 - 0.045 * i / 45), math.sin(i / 10 * 6.283) * (0.165 - 0.045 * i / 45), 0.185 + 0.245 * i / 45) for i in range(46)]
f_hel = path(hel, [0.0225] * 46)
f_top = union(torus((0, 0, 0.485), 0.105, 0.036), lathe([(0, 0.455), (0.105, 0.455), (0.09, 0.53), (0, 0.54)], r=0.006), k=0.015)
f_orb = ball((0, 0, 0.625), 0.105)
f_claw = union(*[path([(math.cos(a) * 0.10, math.sin(a) * 0.10, 0.50), (math.cos(a) * 0.142, math.sin(a) * 0.142, 0.59), (math.cos(a) * 0.112, math.sin(a) * 0.112, 0.680)], [0.020, 0.018, 0.010]) for a in (0.52, 2.62, 4.71)])
w = union(f_foot, f_ring, f_hel, f_top, half((0, 0, 1), 0)); S3 = ((-0.42, -0.42, 0), (0.42, 0.42, 0.78))
build('coil', [Part(f, *S3, t, p, h).shade(w, 0.1) for f, t, p, h in ((f_foot, 520, 5, R), (f_ring, 300, 0, 0.011), (f_core, 90, 5, R), (f_hel, 1100, 4, 0.008), (f_top, 360, 4, 0.011), (f_claw, 260, 4, 0.008))])
build('orb', [Part(ball((0, 0, 0), 0.105), (-0.11,) * 3, (0.11,) * 3, 220, 8, 0.012)])

# ---------- декорации ----------
def isle(seed, rx, ry, h):
    r = np.random.RandomState(seed); s = V(rx, ry, 1)
    gr = lambda p: -smin(-(lathe([(0, -0.22), (0.86, -0.20), (0.99, -0.10), (0.96, -0.01), (0.80, 0.06), (0, 0.10)], r=0.02)(p / s + V(0, 0, 0) + np.c_[0.06 * noise(p / s, 0.35, seed), 0.06 * noise(p / s, 0.4, seed + 1), 0 * p[:, 0]]) * min(rx, ry)), -(lip(p, seed) * 1.5 - 0.02 - p[:, 2]) * 0.8, 0.04)
    ns = [(0, 0, 1)] + [(math.cos(a), math.sin(a), -u) for a, u in zip(np.linspace(0, 6.283, 11)[:-1] + r.uniform(-0.2, 0.2, 10), r.uniform(0.35, 0.8, 10))]
    f = planes((0, 0, 0), ns, [-0.12] + list(r.uniform(0.86, 0.98, 10)), 0.03); rk = lambda p: f(p / V(rx, ry, h) * V(1, 1, 1)) * min(rx, ry, h) * 0.8
    return gr, rk
def isle_parts(seed, rx, ry, h, t=700):
    g, k = isle(seed, rx, ry, h); w = union(g, k)
    def rc(q): z = q.v[:, 2] / h; return bands(z + 0.05 * noise(q.v, 0.7, 5), [(-1.6, '6d5a9c'), (-0.9, '96608f'), (-0.45, 'd98068'), (-0.1, 'f0b482')])
    b = ((-rx * 1.15, -ry * 1.15, -h * 1.9), (rx * 1.15, ry * 1.15, 0.2)); return g, k, [paint(Part(g, (b[0][0], b[0][1], -0.45), (b[1][0], b[1][1], 0.2), t, 0, 0.035), grass_col, w, 0.3), paint(Part(k, b[0], (b[1][0], b[1][1], -0.05), t // 2, 0, 0.05), rc, w, 0.5)]
def tree(c, s, seed, pal=('d6466b', 'ff8f7a', 'ffd0a0')):
    r = np.random.RandomState(seed); c = V(*c)
    tr = path([tuple(c), tuple(c + V(0.03, 0.02, 0.35) * s), tuple(c + V(-0.02, 0.0, 0.75) * s)], [0.10 * s, 0.065 * s, 0.05 * s])
    bl = [ell(tuple(c + V(x, y, z) * s), (q * s, q * s, q * 0.86 * s)) for x, y, z, q in [(0, 0, 1.05, 0.40), (0.27, 0.05, 0.88, 0.28), (-0.27, 0.02, 0.92, 0.29), (0.05, -0.25, 0.86, 0.27), (0.0, 0.24, 0.92, 0.27), (0.10, 0.02, 1.33, 0.25)]]
    lf = union(*bl, k=0.05 * s); lf2 = lambda p: lf(p) + 0.030 * s * noise((p - c) / s, 2.4, seed)
    w = union(tr, lf); lo, hi = tuple(c - V(0.62, 0.6, 0.02) * s), tuple(c + V(0.62, 0.6, 1.65) * s)
    return [paint(Part(tr, lo, tuple(c + V(0.6, 0.6, 0.9) * s), 90, 0, 0.022 * s + 0.004), flat('8a5a4a'), w), paint(Part(lf2, lo, hi, 620, 0, 0.030 * s), lambda q: bands((q.v[:, 2] - c[2]) / s + 0.25 * q.n[:, 2] + 0.10 * noise(q.v, 3, 2), [(0.6, pal[0]), (1.05, pal[1]), (1.6, pal[2])]), w, 0.3)]
# остров с мельницей
g, k, P1 = isle_parts(31, 1.55, 1.25, 1.1, 900)
mill = lathe([(0, 0), (0.42, 0), (0.33, 0.55), (0.27, 1.12), (0, 1.13)], (0.35, 0.15, 0.04), 0.02); roof = lathe([(0, 0), (0.38, 0.0), (0.36, 0.05), (0.06, 0.42), (0, 0.44)], (0.35, 0.15, 1.13), 0.02)
door = box((0.35, -0.225, 0.27), (0.10, 0.05, 0.20), 0.05); win = torus((0.35, -0.135, 0.78), 0.085, 0.022, rot(x=84)); hub = cone((0.35, -0.10, 1.02), (0.35, -0.34, 1.05), 0.05, 0.06)
w = union(mill, roof, g); bx = ((-0.2, -0.5, 0), (0.9, 0.7, 1.7))
stripes = lambda q: mixc(np.tile(hx('fbeed6'), (len(q.v), 1)), np.tile(hx('f2c9a0'), (len(q.v), 1)), (np.sin(q.v[:, 2] * 26) > 0.8) * 1.0)
P1 += [paint(Part(mill, *bx, 420, 0, 0.022), stripes, w, 0.3), paint(Part(roof, *bx, 300, 0, 0.022), lambda q: bands(q.v[:, 2], [(1.1, '3a4fb0'), (1.6, '6f8cf0')]), w), paint(Part(door, *bx, 90, 0, 0.018), flat('a8623a'), w), paint(Part(win, *bx, 160, 0, 0.012), flat('e8904a'), w), paint(Part(hub, *bx, 70, 0, 0.016), copper, w)]
P1 += tree((-0.78, 0.05, 0.04), 0.95, 3) + tree((1.10, 0.42, 0.02), 0.62, 5)
build('isle_mill', P1, True)
blades = union(*[lambda p, a=a: box((0.0, 0, 0.42), (0.115, 0.016, 0.30), 0.012)(p @ rot(y=a) if True else p) for a in (0, 90, 180, 270)]); spars = union(cone((-0.74, 0, 0), (0.74, 0, 0), 0.02, 0.02), cone((0, 0, -0.74), (0, 0, 0.74), 0.02, 0.02))
w = union(blades, spars); b = ((-0.78, -0.06, -0.78), (0.78, 0.06, 0.78))
build('blades', [paint(Part(blades, *b, 260, 0, 0.018), lambda q: mixc(np.tile(hx('fff3dc'), (len(q.v), 1)), np.tile(hx('ff7a5c'), (len(q.v), 1)), (np.hypot(q.v[:, 0], q.v[:, 2]) > 0.56) * 1.0), w), paint(Part(union(spars, ball((0, -0.02, 0), 0.07)), *b, 160, 0, 0.014), copper, w)], True)
# остров с громоотводом
g, k, P2 = isle_parts(47, 1.25, 1.1, 1.3, 800)
pl = lathe([(0, 0), (0.50, 0), (0.46, 0.12), (0.30, 0.17), (0.24, 0.22), (0.15, 1.35), (0, 1.36)], (0, 0, 0.05), 0.015); rg = union(*[torus((0, 0, 0.45 + i * 0.22), 0.27 - i * 0.022, 0.042) for i in range(5)]); orb = ball((0, 0, 1.66), 0.27); neck = lathe([(0, 1.36), (0.20, 1.36), (0.10, 1.46), (0, 1.47)], (0, 0, 0.03), 0.01)
w = union(pl, rg, orb, g); bx = ((-0.6, -0.6, 0), (0.6, 0.6, 2.0))
P2 += [paint(Part(pl, *bx, 300, 0, 0.022), flat('5a56a0'), w, 0.3), paint(Part(rg, *bx, 900, 1, 0.018), copper, w), paint(Part(neck, *bx, 120, 1, 0.02), copper, w), paint(Part(orb, *bx, 320, 2, 0.025), lambda q: bands(q.v[:, 2], [(1.4, 'ffb62e'), (1.9, 'fff3a0')]), w, 0.1, 0.4)]
P2 += tree((-0.80, 0.30, 0.0), 0.60, 8, ('2f8f8a', '58cfa0', 'c8f5a8')) + tree((0.82, -0.20, 0.0), 0.50, 9)
build('isle_rod', P2, True)
# лесной остров
g, k, P3 = isle_parts(53, 1.4, 1.0, 0.9, 700); bo = boulder((0.55, -0.45, 0.05), (0.26, 0.22, 0.26), 6)
P3 += tree((-0.45, 0.10, 0.04), 1.05, 12) + tree((0.42, 0.28, 0.04), 0.80, 13, ('2f8f8a', '58cfa0', 'c8f5a8')) + [paint(Part(bo, (0.1, -0.8, 0), (0.95, -0.1, 0.45), 160, 0, 0.025), moss_col, union(bo, g))]
build('isle_wood', P3, True)
# облака
for i in range(2):
    r = np.random.RandomState(i + 2); bl = [ell((x, r.uniform(-0.12, 0.12), 0.10 + 0.30 * (1 - abs(x) ** 1.6) * r.uniform(0.6, 1.1)), (q, q * 0.9, q * 0.80)) for x, q in zip(np.linspace(-1.0, 1.0, 7), 0.30 + 0.24 * (1 - np.abs(np.linspace(-1, 1, 7))) + r.uniform(-0.03, 0.05, 7))]
    f = union(*bl, k=0.10); f = both(f, half((0, 0, -1), 0.08), 0.10)
    q = Part(f, (-1.5, -0.7, -0.2), (1.5, 0.7, 1.0), 620, 3, 0.04); q.shade(f, 0.4); q.col = bands(q.v[:, 2] * 0.9 + 0.30 * q.n[:, 2] + 0.25 * (q.ao - 0.7), [(-0.25, 'a9b8f0'), (0.10, 'dfe6ff'), (0.45, 'ffffff')]); build(f'cloud_{i}', [q], True)
# пучки травы и цветы: дешёвая геометрия руками
class Raw: pass
def cards(name, blades_, pal):
    v, t, n, c = [], [], [], []
    for (x, y), ang, lean, h, wd, c0, c1 in blades_:
        o = len(v); d = V(math.cos(ang), math.sin(ang), 0); s = V(-d[1], d[0], 0) * wd; b = V(x, y, 0); m = b + d * lean * 0.35 + V(0, 0, h * 0.55); e = b + d * lean + V(0, 0, h)
        v += [b - s, b + s, m - s * 0.8, m + s * 0.8, e]; t += [(o, o + 1, o + 3), (o, o + 3, o + 2), (o + 2, o + 3, o + 4), (o + 1, o, o + 3), (o + 3, o, o + 2), (o + 3, o + 2, o + 4)]; nn = V(0, -0.35, 1) / 1.06; n += [nn] * 5; c += [hx(c0)] * 2 + [(hx(c0) + hx(c1)) / 2] * 2 + [hx(c1)]
    q = Raw(); q.v, q.t, q.n, q.col, q.pal, q.uv2 = np.array(v), np.array(t), np.array(n), np.array(c), pal, np.zeros((len(v), 2)); build(name, [q], True)
r = np.random.RandomState(1)
cards('tuft', [((r.uniform(-0.05, 0.05), r.uniform(-0.03, 0.03)), a, r.uniform(0.03, 0.08), r.uniform(0.10, 0.18), 0.017, '2f9f80', '9df0a0') for a in np.linspace(0, 6.283, 8)[:-1]], 0)
petals = []
for (x, y, h) in ((0, 0, 0.13), (0.10, 0.05, 0.09)):
    petals.append(((x, y), 0.6, 0.0, h, 0.008, '2f9f80', '7fd88a'))
cards('stem', petals, 0)
f = union(*[ell((x + math.cos(a) * 0.032, y + math.sin(a) * 0.032, h), (0.030, 0.030, 0.014)) for x, y, h in ((0, 0, 0.135), (0.10, 0.05, 0.095)) for a in np.linspace(0, 6.283, 6)[:-1]]); f2 = union(ball((0, 0, 0.145), 0.02), ball((0.10, 0.05, 0.105), 0.02))
build('flower', [paint(Part(f, (-0.08, -0.08, 0.07), (0.18, 0.13, 0.17), 160, 0, 0.007), flat('fff6f0'), f), paint(Part(f2, (-0.08, -0.08, 0.07), (0.18, 0.13, 0.17), 60, 0, 0.007), flat('ffc62e'), f2)], True)
# искра: для частиц и звёзд оглушения
build('star', [paint(Part(lambda p: planes((0, 0, 0), [(math.cos(a), 0, math.sin(a)) for a in np.linspace(0, 6.283, 6)[:-1]], [0.05] * 5, 0.004)(p) * 0 + np.maximum(np.hypot(p[:, 0], p[:, 2]) - 0.075 - 0.032 * np.cos(5 * np.arctan2(p[:, 0], p[:, 2])), np.abs(p[:, 1]) - 0.022) * 0.7 - 0.012, (-0.14, -0.05, -0.14), (0.14, 0.05, 0.14), 200, 2, 0.009), flat('ffd62e'), ball((0, 0, 9), 0.1))], True)
worker_done()
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'models')
bpy.ops.export_scene.gltf(filepath=OUT + '/arena.glb', export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_materials='NONE', export_animations=False, export_yup=True)
print('размер', os.path.getsize(OUT + '/arena.glb') // 1024, 'КБ')
