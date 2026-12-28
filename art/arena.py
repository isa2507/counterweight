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
# ---------- клетка острова: каменная плита со скруглённым краем ----------
slab = box((0, 0, -0.15), (0.496, 0.496, 0.15), 0.045)
def rock(seed):
    r = np.random.RandomState(seed); ns, ds = [(0, 0, 1)], [-0.16]
    for i in range(7):
        a = (i + r.uniform(-0.25, 0.25)) / 7 * 6.283; ns.append((math.cos(a), math.sin(a), -r.uniform(0.18, 0.42))); ds.append(r.uniform(0.44, 0.50) + 0.02)
    for i in range(5):
        a = (i + r.uniform(-0.3, 0.3)) / 5 * 6.283; ns.append((math.cos(a) * 0.8, math.sin(a) * 0.8, -r.uniform(0.75, 1.0))); ds.append(r.uniform(0.80, 0.98))
    return both(planes((0, 0, 0), ns, ds, 0.012), box((0, 0, -0.7), (0.470, 0.470, 0.8), 0.04), 0.02)
def rock_col(q):
    z = q.v[:, 2] + 0.05 * noise(q.v, 0.9, 5); return bands(z, [(-1.30, '4b3a78'), (-0.85, '7a4a78'), (-0.45, 'b86a56'), (-0.16, 'e09a58')])
for i in range(3): build(f'rock_{i}', [paint(Part(rock(i + 11), (-0.52, -0.52, -1.40), (0.52, 0.52, -0.12), 140, 0, R * 1.3), rock_col, union(slab, rock(i + 11)), 0.3)], True)

# ---------- точная геометрия руками: где упрощение сетки портит форму ----------
class Raw: pass
def raw(faces, col, pal):
    """Плоские многоугольники: [(точки против часовой, цвет)]."""
    v, t, n, c = [], [], [], []
    for pts, h in faces:
        o = len(v); P = np.array(pts, float); nn = np.cross(P[1] - P[0], P[2] - P[0]); nn /= np.linalg.norm(nn); v += list(P); n += [nn] * len(P); c += [hx(h or col)] * len(P); t += [(o, o + i, o + i + 1) for i in range(1, len(P) - 1)]
    q = Raw(); q.v, q.t, q.n, q.col, q.pal, q.uv2 = np.array(v), np.array(t), np.array(n), np.array(c), pal, np.zeros((len(v), 2)); return q
BOLT = [(0.05, 0.19), (-0.115, -0.035), (-0.015, -0.035), (-0.05, -0.19), (0.115, 0.045), (0.012, 0.045)]
def bolt(s, z0, z1, col, side, pal, grow=0.0):
    P = [np.array(q) * s for q in BOLT]
    if grow:
        O = []
        for i in range(6):
            a, b, d = P[i - 1], P[i], P[(i + 1) % 6]; u = (b - a) / np.linalg.norm(b - a); w_ = (d - b) / np.linalg.norm(d - b); n1, n2 = V(u[1], -u[0]), V(w_[1], -w_[0]); m = n1 + n2; m /= np.linalg.norm(m); O.append(b + m * grow / max(m @ n1, 0.45))
        P = O
    T = lambda i, z: (P[i][0], P[i][1], z); top = [[T(5, z1), T(0, z1), T(1, z1), T(2, z1)], [T(2, z1), T(3, z1), T(4, z1), T(5, z1)]]
    return raw([(q, None) for q in top] + [([T(i, z0), T((i + 1) % 6, z0), T((i + 1) % 6, z1), T(i, z1)], side) for i in range(6)], col, pal)

# ---------- препятствия: каждое занимает всю клетку, верх светлый, лицо темнее ----------
def fold4(p):  # четыре одинаковых боковых грани
    q = p.copy(); sw = np.abs(p[:, 0]) > np.abs(p[:, 1]); q[sw, 0], q[sw, 1] = -p[sw, 1] * np.sign(p[sw, 0]), p[sw, 0] * np.sign(p[sw, 0]); neg = q[:, 1] > 0; q[neg, 0] *= -1; q[neg, 1] *= -1; return q
def zigzag(c, s, t, r):  # молния-эмблема, лежит в плоскости XY
    P2 = [(0.05, 0.19), (-0.115, -0.035), (-0.015, -0.035), (-0.05, -0.19), (0.115, 0.045), (0.012, 0.045)]; P2 = [np.array(q) * s for q in P2]; c = V(*c)
    def f(p):
        q = p - c; x, y = q[:, 0], q[:, 1]; d = np.full(len(p), 1e9); sg = np.ones(len(p))
        for i in range(6):
            a, b = P2[i], P2[i - 1]; e = b - a; wx, wy = x - a[0], y - a[1]; u = np.clip((wx * e[0] + wy * e[1]) / (e @ e), 0, 1); d = np.minimum(d, (wx - e[0] * u) ** 2 + (wy - e[1] * u) ** 2)
            c1, c2, c3 = y >= a[1], y < b[1], e[0] * wy > e[1] * wx; sg[(c1 & c2 & c3) | (~c1 & ~c2 & ~c3)] *= -1
        d2 = sg * np.sqrt(d); z = np.abs(q[:, 2]) - t; return np.minimum(np.maximum(d2, z), 0) + np.hypot(np.maximum(d2, 0), np.maximum(z, 0)) - r
    return f
def tile():  # плита: ровный верх, светлая фаска, тёмный бок
    F, h, b = [], 0.501, 0.040
    F.append(([(-h + b, -h + b, 0), (h - b, -h + b, 0), (h - b, h - b, 0), (-h + b, h - b, 0)], '6a72a6'))
    for k, e in ((0, '4d5284'), (90, '5a6094'), (180, '8b95c8'), (270, '5a6094')):
        M = rot(z=k); q = lambda *p: tuple(M @ V(*p)); F.append(([q(-h, -h, -b), q(h, -h, -b), q(h - b, -h + b, 0), q(-h + b, -h + b, 0)], e)); F.append(([q(-h, -h, -0.30), q(h, -h, -0.30), q(h, -h, -b), q(-h, -h, -b)], '3f3f74'))
    return raw(F, '6a72a6', 0)
build('top', [tile()], True)
ground = half((0, 0, 1), 0)
copper = lambda q: bands(q.curv - 0.5, [(-0.5, 'a4531f'), (0.0, 'ffae3d'), (0.4, 'ffe28a')])
# --- ящик: крупная рама, три доски, молния на крышке ---
CB = V(0.478, 0.478, 0.36); CC = V(0, 0, 0.365); CE = 0.058
def frame(p):
    q = np.abs(p - CC) - (CB - 0.018); w = np.abs(q + CE) - CE; x, y, z = q.T; a, b, c = w.T
    L = lambda i, j, k: np.sqrt(np.maximum(i, 0) ** 2 + np.maximum(j, 0) ** 2 + np.maximum(k, 0) ** 2) + np.minimum(np.maximum(i, np.maximum(j, k)), 0)
    return np.minimum(np.minimum(L(x, b, c), L(a, y, c)), L(a, b, z)) - 0.018
def core(p):
    q = fold4(p); d = box(CC, CB - 0.042, 0.01)(p); side = np.abs(p[:, 2] - CC[2]) < CB[2] - 0.05
    gv = np.where(side, (q[:, 2] - CC[2]) / 0.24 + 0.5, (p[:, 0]) / 0.245 + 0.5); return d + 0.030 * np.exp(-((gv - np.round(gv)) * 0.24 / 0.016) ** 2)
def corners():  # уголки: по треугольной накладке на каждую грань, с торцом
    F, L, B2 = [], 0.215, CB + 0.006
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                S = V(sx, sy, sz); A = CC + S * B2; X, Y, Z = [A - S * V(*e) * L for e in ((1, 0, 0), (0, 1, 0), (0, 0, 1))]
                for a, b, k in ((X, Y, 2), (Y, Z, 0), (Z, X, 1)):
                    n_ = V(0, 0, 0); n_[k] = S[k]; tri = [A, a, b]
                    if np.cross(a - A, b - A) @ n_ < 0: tri = [A, b, a]
                    F.append((tri, 'ffb84a' if k == 2 else 'f09a30')); d = n_ * 0.03; F.append(([tri[2], tri[1], tri[1] - d, tri[2] - d], '9c4a1c'))
    return raw(F, 'ffb84a', 6)
w = union(core, frame, ground); SC = ((-0.52, -0.52, -0.01), (0.52, 0.52, 0.78))
def plank_col(q):
    f = fold4(q.v); side = np.abs(q.v[:, 2] - CC[2]) < CB[2] - 0.05; i = np.floor(np.where(side, (f[:, 2] - CC[2]) / 0.24 + 0.5, q.v[:, 0] / 0.245 + 0.5)); k = np.sin(i * 12.9 + side * 3) * 0.5 + 0.5
    return mixc(np.tile(hx('ffa23c'), (len(k), 1)), np.tile(hx('f58a2a'), (len(k), 1)), k)
build('crate', [paint(Part(core, *SC, 420, 4, 0.0125), plank_col, w, 0.10, 0.6), paint(Part(frame, *SC, 520, 4, 0.0125), flat('d9641e'), w, 0.10, 0.8), corners(), bolt(1.62, 0.66, 0.726, '6b2a1c', '6b2a1c', 6, 0.050), bolt(1.62, 0.70, 0.760, 'ffe23a', 'e08a1c', 6)], True)
# --- несокрушимый блок: глазурованный изолятор с медным контактом ---
def block(p):
    d = box((0, 0, 0.375), (0.484, 0.484, 0.375), 0.085)(p); side = p[:, 2] < 0.63
    d = d + side * 0.036 * sum(np.exp(-((p[:, 2] - z) / 0.022) ** 2) for z in (0.215, 0.430))
    m = np.maximum(np.abs(p[:, 0]), np.abs(p[:, 1])); r = np.where(np.minimum(np.abs(p[:, 0]), np.abs(p[:, 1])) > 0.22, np.hypot(np.abs(p[:, 0]) - 0.22, np.abs(p[:, 1]) - 0.22) + 0.22, m)
    return d + (~side) * 0.022 * np.exp(-((r - 0.345) / 0.020) ** 2)
f_bolt = union(lathe([(0, 0.70), (0.225, 0.70), (0.215, 0.785), (0.150, 0.80), (0, 0.80)], r=0.014), ell((0, 0, 0.80), (0.135, 0.135, 0.095)), k=0.02)
w = union(block, f_bolt, ground); SB = ((-0.52, -0.52, -0.01), (0.52, 0.52, 0.92))
def block_col(q):
    z = q.v[:, 2]; c = bands(z, [(0.0, '0b7d92'), (0.20, '12a0ae'), (0.66, '1cc4c2'), (0.75, '35dccf')]); band = (np.abs(z - 0.322) < 0.100) * 1.0
    return mixc(c, np.tile(hx('fff0cf'), (len(z), 1)), band)
build('tower', [paint(Part(block, *SB, 900, 5, R), block_col, w, 0.12, 0.8), paint(Part(f_bolt, *SB, 300, 1, 0.011), copper, w, 0.12, 0.7)], True)
# --- бочка с цветущим кустом ---
def barrel(p):
    a = np.arctan2(p[:, 1], p[:, 0]) * 12 / 6.283; return lathe([(0, 0.0), (0.345, 0.0), (0.420, 0.20), (0.420, 0.34), (0.385, 0.48), (0, 0.48)], r=0.016)(p) + 0.020 * np.exp(-((a - np.round(a)) / 0.06) ** 2) * (np.hypot(p[:, 0], p[:, 1]) > 0.3)
hoops = union(*[lathe([(r - 0.03, z - 0.040), (r + 0.024, z - 0.040), (r2 + 0.024, z + 0.040), (r2 - 0.03, z + 0.040)], r=0.006) for r, r2, z in ((0.366, 0.392, 0.095), (0.424, 0.412, 0.330))])
r_ = np.random.RandomState(4); LB = [((0.0, 0.0, 0.62), 0.33)] + [((math.cos(a) * 0.25, math.sin(a) * 0.25, 0.56 + 0.03 * math.sin(a * 3)), 0.215) for a in np.linspace(0, 6.283, 8)[:-1]] + [((math.cos(a) * 0.12, math.sin(a) * 0.12, 0.80), 0.20) for a in (0.4, 2.5, 4.6)]
f_bush = union(*[ell(c, (q, q, q * 0.86)) for c, q in LB], k=0.025); leaf = lambda p: f_bush(p) + 0.016 * noise(p, 2.8, 3)
FL = [(0.02, -0.42, 0.62), (-0.30, -0.26, 0.70), (0.31, -0.24, 0.66), (-0.05, -0.18, 0.93), (0.20, 0.12, 0.92), (-0.24, 0.10, 0.88)]
def flower(c, s, petals=True):
    n = V(c[0], c[1], (c[2] - 0.50) * 1.1); n /= np.linalg.norm(n); x = np.cross(n, V(0.3, 1, 0.2)); x /= np.linalg.norm(x); y = np.cross(n, x); M = np.stack([x, y, n], 1); c = V(*c)
    if not petals: return ell(tuple(c + n * 0.028), (0.036 * s,) * 3)
    return union(*[ell(tuple(c + (x * math.cos(a) + y * math.sin(a)) * 0.058 * s), (0.050 * s, 0.050 * s, 0.026), M) for a in np.linspace(0, 6.283, 6)[:-1]], k=0.004)
f_pet, f_mid = union(*[flower(c, 1.25) for c in FL]), union(*[flower(c, 1.25, False) for c in FL])
w = union(barrel, hoops, leaf, ground); SF = ((-0.52, -0.52, -0.01), (0.52, 0.54, 1.06))
stave = lambda q: mixc(np.tile(hx('c86a34'), (len(q.v), 1)), np.tile(hx('b25526'), (len(q.v), 1)), np.sin(np.round(np.arctan2(q.v[:, 1], q.v[:, 0]) * 12 / 6.283 + 0.5) * 7.7) * 0.5 + 0.5)
build('barrel', [paint(Part(barrel, *SF, 380, 4, 0.012), stave, w, 0.14, 0.7), paint(Part(hoops, *SF, 260, 1, 0.010), copper, w, 0.1, 0.6),
                 paint(Part(leaf, *SF, 760, 0, 0.014), lambda q: bands(q.v[:, 2] + 0.16 * q.n[:, 2], [(0.40, '1f8a4c'), (0.66, '3cc04a'), (0.95, '9cf04e')]), leaf, 0.16),
                 paint(Part(f_pet, *SF, 560, 0, 0.009), lambda q: mixc(np.tile(hx('ff5fa2'), (len(q.v), 1)), np.tile(hx('ffb3d6'), (len(q.v), 1)), np.clip(q.curv * 2 - 1, 0, 1)), f_pet, 0.05, 0.4), paint(Part(f_mid, *SF, 160, 2, 0.009), flat('ffdc3a'), f_mid, 0.05, 0.2)], True)
# --- кристаллы на камне ---
def boulder(c, s, seed, n=13):
    r = np.random.RandomState(seed); ns = r.normal(size=(n, 3)); ns[:, 2] = np.abs(ns[:, 2]) * 0.8 + 0.05; ns = np.concatenate([ns, [(1, 0.1, 0.2), (-1, 0.1, 0.25), (0.1, 1, 0.2), (0, -1, 0.3)]])
    f = planes((0, 0, 0), ns, r.uniform(0.80, 1.0, len(ns)), 0.05); c = V(*c); s = V(*s); return lambda p: f((p - c) / s) * s.min()
base_ = both(planes((0, 0, 0.0), [(math.cos(a), math.sin(a), 0.35) for a in np.linspace(0.2, 6.48, 10)[:-1]] + [(0, 0, 1), (0.3, -0.6, 1), (-0.5, 0.2, 1)], [0.46, 0.47, 0.45, 0.47, 0.46, 0.47, 0.45, 0.47, 0.46, 0.27, 0.36, 0.34], 0.012), half((0, 0, -1), 0.0), 0.01)
crys = lambda c, h, w, rt, seed: (lambda p, f=planes((0, 0, 0), [(math.cos(i / 6 * 6.283 + seed), math.sin(i / 6 * 6.283 + seed), 0.0) for i in range(6)] + [(math.cos(i / 6 * 6.283 + seed) * 0.86, math.sin(i / 6 * 6.283 + seed) * 0.86, 0.52) for i in range(6)] + [(0, 0, -1)], [w] * 6 + [h * 0.52] * 6 + [0.1], 0.003): f((p - V(*c)) @ rt))
f_cr = union(crys((0.0, 0.10, 0.22), 0.92, 0.185, rot(x=-5), 0.52), crys((-0.23, 0.0, 0.18), 0.66, 0.140, rot(y=-20, x=4), 0.52), crys((0.23, 0.02, 0.18), 0.70, 0.145, rot(y=19), 0.52), crys((-0.07, -0.25, 0.14), 0.50, 0.120, rot(x=20, y=-6), 0.52), crys((0.20, -0.25, 0.12), 0.36, 0.095, rot(x=22, y=20), 0.52))
w = union(base_, f_cr, ground); S2 = ((-0.56, -0.56, -0.03), (0.56, 0.52, 1.16))
def crys_col(q):  # каждая грань одним тоном
    return bands(q.v[:, 2] * 0.55 + 0.55 * q.n[:, 2] - 0.30 * q.n[:, 0], [(-0.25, '8b2fd0'), (0.15, 'd04df0'), (0.55, 'ff8df2'), (0.95, 'ffe0fb')])
build('boulder', [paint(Part(base_, *S2, 220, 0, R), lambda q: bands(q.v[:, 2] + 0.12 * q.n[:, 2], [(0, '4a3f7a'), (0.38, '8c7fc0')]), w), paint(Part(f_cr, *S2, 520, 2, 0.011), crys_col, w, 0.1, 0.5)], True)

# ---------- катушка (палитра: 0 - цвет игрока, 4 - медь, 8 - свечение): размером с клетку ----------
f_foot = union(lathe([(0, 0.0), (0.385, 0.0), (0.420, 0.060), (0.400, 0.135), (0.300, 0.190), (0, 0.195)], r=0.014), *[ell((math.cos(a) * 0.36, math.sin(a) * 0.36, 0.055), (0.115, 0.115, 0.055)) for a in (0.52, 2.62, 4.71)], k=0.05)
f_ring = torus((0, 0, 0.150), 0.345, 0.048)
f_hel = union(*[torus((0, 0, z), r, 0.060) for z, r in ((0.262, 0.245), (0.390, 0.215))])
f_core = lathe([(0, 0.18), (0.215, 0.18), (0.180, 0.50), (0, 0.50)], r=0.01)
f_claw = union(*[path([(math.cos(a) * 0.17, math.sin(a) * 0.17, 0.48), (math.cos(a) * 0.300, math.sin(a) * 0.300, 0.62), (math.cos(a) * 0.285, math.sin(a) * 0.285, 0.760)], [0.050, 0.046, 0.026]) for a in (0.52, 2.62, 4.71)])
w = union(f_foot, f_ring, f_hel, ground); S3 = ((-0.50, -0.50, 0), (0.50, 0.50, 0.85))
build('coil', [Part(f, *S3, t, p, h).shade(w, 0.1) for f, t, p, h in ((f_foot, 420, 5, R), (f_ring, 300, 0, 0.011), (f_core, 60, 5, R), (f_hel, 620, 4, 0.011), (f_claw, 240, 5, 0.010))])
build('orb', [Part(ball((0, 0, 0), 0.250), (-0.26,) * 3, (0.26,) * 3, 300, 8, 0.012)])

# ---------- трава в щелях между плитами ----------
def cards(name, blades_, pal):
    v, t, n, c = [], [], [], []
    for (x, y), ang, lean, h, wd, c0, c1 in blades_:
        o = len(v); d = V(math.cos(ang), math.sin(ang), 0); s = V(-d[1], d[0], 0) * wd; b = V(x, y, 0); m = b + d * lean * 0.35 + V(0, 0, h * 0.55); e = b + d * lean + V(0, 0, h)
        v += [b - s, b + s, m - s * 0.8, m + s * 0.8, e]; t += [(o, o + 1, o + 3), (o, o + 3, o + 2), (o + 2, o + 3, o + 4), (o + 1, o, o + 3), (o + 3, o, o + 2), (o + 3, o + 2, o + 4)]; nn = V(0, -0.35, 1) / 1.06; n += [nn] * 5; c += [hx(c0)] * 2 + [(hx(c0) + hx(c1)) / 2] * 2 + [hx(c1)]
    q = Raw(); q.v, q.t, q.n, q.col, q.pal, q.uv2 = np.array(v), np.array(t), np.array(n), np.array(c), pal, np.zeros((len(v), 2)); build(name, [q], True)
r = np.random.RandomState(1)
cards('tuft', [((r.uniform(-0.05, 0.05), r.uniform(-0.03, 0.03)), a, r.uniform(0.05, 0.11), r.uniform(0.15, 0.26), 0.026, '4fa83e', 'd6f07a') for a in np.linspace(0, 6.283, 8)[:-1]], 0)
worker_done()
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'models')
bpy.ops.export_scene.gltf(filepath=OUT + '/arena.glb', export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_materials='NONE', export_animations=False, export_yup=True)
print('размер', os.path.getsize(OUT + '/arena.glb') // 1024, 'КБ')
