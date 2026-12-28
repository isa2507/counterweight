"""Лепка моделей: объёмы задаются функциями расстояния, плавно сливаются,
превращаются в сетку и упрощаются в Blender. Ось Z вверх, лицо смотрит в -Y."""
import hashlib, os, subprocess, sys
import numpy as np, bpy, bmesh
from skimage.measure import marching_cubes

V = lambda *a: np.array(a, dtype=np.float64)

# ---------- формы ----------
def ball(c, r):
    c = V(*c)
    return lambda p: np.linalg.norm(p - c, axis=1) - r

def ell(c, r, rot=None):
    c, r = V(*c), V(*r)
    def f(p):
        q = p - c
        if rot is not None: q = q @ rot
        k0 = np.linalg.norm(q / r, axis=1); k1 = np.linalg.norm(q / (r * r), axis=1)
        return k0 * (k0 - 1) / np.maximum(k1, 1e-9)
    return f

def cone(a, b, r1, r2):
    """Капсула с разными радиусами на концах."""
    a, b = V(*a), V(*b)
    ab = b - a; L2 = ab @ ab
    def f(p):
        t = np.clip(((p - a) @ ab) / L2, 0, 1)
        return np.linalg.norm(p - (a + t[:, None] * ab), axis=1) - (r1 + (r2 - r1) * t)
    return f

def path(pts, radii, k=0.0):
    """Плавная прядь/труба через точки."""
    pts = [V(*q) for q in pts]
    fs = [cone(pts[i], pts[i + 1], radii[i], radii[i + 1]) for i in range(len(pts) - 1)]
    return union(*fs, k=k)

def bez(a, b, c, n=7):
    a, b, c = V(*a), V(*b), V(*c)
    return [tuple((1 - t) ** 2 * a + 2 * t * (1 - t) * b + t * t * c) for t in np.linspace(0, 1, n)]

def strand(a, b, c, r, tip=0.006, n=7, peak=0.3):
    ts = np.linspace(0, 1, n)
    rad = [tip + (r - tip) * (1 - max(0, (t - peak) / (1 - peak)) ** 1.6) * (0.75 + 0.25 * min(1, t / max(peak, 1e-3))) for t in ts]
    return path(bez(a, b, c, n), rad)

def box(c, h, r=0.02, rot=None):
    c, h = V(*c), V(*h) - r
    def f(p):
        q = p - c
        if rot is not None: q = q @ rot
        q = np.abs(q) - h
        return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - r
    return f

def torus(c, R, r, rot=None, sq=(1, 1)):
    c = V(*c)
    def f(p):
        q = p - c
        if rot is not None: q = q @ rot
        q = q / V(sq[0], sq[1], 1)
        return np.hypot(np.hypot(q[:, 0], q[:, 1]) - R, q[:, 2]) - r
    return f

def lathe(profile, c=(0, 0, 0), r=0.0, rot=None, sq=(1, 1), warp=None):
    """Тело вращения по многоугольнику (радиус, высота)."""
    P = np.array(profile, dtype=float); c = V(*c)
    def f(p):
        q = p - c
        if rot is not None: q = q @ rot
        if warp is not None: q = warp(q)
        x = np.hypot(q[:, 0] / sq[0], q[:, 1] / sq[1]); y = q[:, 2]
        d = (x - P[0, 0]) ** 2 + (y - P[0, 1]) ** 2
        s = np.ones(len(p)); n = len(P)
        for i in range(n):
            a, b = P[i], P[i - 1]
            e = b - a; wx, wy = x - a[0], y - a[1]
            t = np.clip((wx * e[0] + wy * e[1]) / max(e @ e, 1e-12), 0, 1)
            d = np.minimum(d, (wx - e[0] * t) ** 2 + (wy - e[1] * t) ** 2)
            c1, c2, c3 = y >= a[1], y < b[1], e[0] * wy > e[1] * wx
            flip = (c1 & c2 & c3) | (~c1 & ~c2 & ~c3)
            s[flip] *= -1
        return s * np.sqrt(d) - r
    return f

def planes(c, ns, ds, k=0.01):
    """Гранёный камень: пересечение полупространств."""
    c = V(*c); ns = np.array(ns, float); ns /= np.linalg.norm(ns, axis=1)[:, None]; ds = np.array(ds, float)
    def f(p):
        v = (p - c) @ ns.T - ds
        m = v.max(axis=1)
        return m + k * np.log(np.exp((v - m[:, None]) / k).sum(axis=1))
    return f

# ---------- операции ----------
def smin(a, b, k):
    if k <= 0: return np.minimum(a, b)
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * h * k / 6

def union(*fs, k=0.0):
    def f(p):
        d = fs[0](p)
        for g in fs[1:]: d = smin(d, g(p), k)
        return d
    return f

def cut(f, g, k=0.0):
    return lambda p: -smin(-f(p), g(p), k)

def both(f, g, k=0.0):
    return lambda p: -smin(-f(p), -g(p), k)

def grow(f, r): return lambda p: f(p) - r
def shell(f, t): return lambda p: np.abs(f(p)) - t
def bend(f, w): return lambda p: f(w(p))
def half(n, d):
    n = V(*n) / np.linalg.norm(n)
    return lambda p: p @ n - d

def mirror(f):
    """Построено для x>0, отражаем."""
    def g(p):
        q = p.copy(); q[:, 0] = np.abs(q[:, 0]); return f(q)
    return g

def rot(x=0, y=0, z=0):
    x, y, z = np.radians([x, y, z])
    X = np.array([[1, 0, 0], [0, np.cos(x), -np.sin(x)], [0, np.sin(x), np.cos(x)]])
    Y = np.array([[np.cos(y), 0, np.sin(y)], [0, 1, 0], [-np.sin(y), 0, np.cos(y)]])
    Z = np.array([[np.cos(z), -np.sin(z), 0], [np.sin(z), np.cos(z), 0], [0, 0, 1]])
    return Z @ Y @ X

def noise(p, s=1.0, seed=0):
    """Гладкий шум -1..1."""
    r = np.random.RandomState(seed); d = np.zeros(len(p))
    for o in range(3):
        for _ in range(4):
            k = r.normal(size=3); k /= np.linalg.norm(k)
            d += np.sin(p @ k * s * 2 ** o * 6.28 + r.uniform(0, 6.28)) / 2 ** o
    return d / 5.0

# ---------- сетка ----------
def grad(f, p, e=0.002):
    g = np.stack([f(p + V(*d) * e) - f(p - V(*d) * e) for d in ((1, 0, 0), (0, 1, 0), (0, 0, 1))], 1)
    return g / np.maximum(np.linalg.norm(g, axis=1), 1e-9)[:, None]

def _mesh(f, lo, hi, h):
    ax = [np.arange(a - 2 * h, b + 3 * h, h) for a, b in zip(lo, hi)]
    g = np.stack(np.meshgrid(*ax, indexing='ij'), -1); sh = g.shape[:3]
    pts = g.reshape(-1, 3)
    d = np.concatenate([f(c) for c in np.array_split(pts, max(1, len(pts) // 400000))]).reshape(sh)
    v, fc, _, _ = marching_cubes(d, 0.0, spacing=(h, h, h))
    # выбросить мелкие оторванные кусочки
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    e = np.concatenate([fc[:, :2], fc[:, 1:]]); n, lab = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(len(v),) * 2), directed=False)
    sz = np.bincount(lab); ok = sz[lab] >= max(20, sz.max() * 0.03)
    if not ok.all():
        fc = fc[ok[fc[:, 0]]]; new = np.cumsum(ok) - 1; v = v[ok]; fc = new[fc]
    return v + V(*[a[0] for a in ax]), fc

# Лепка идёт в нескольких процессах, готовые части лежат в кэше: правка одной детали пересчитывает только её.
CACHE = os.path.expanduser('~/.cache/impulse-clay'); os.makedirs(CACHE, exist_ok=True)
WORK = tuple(map(int, os.environ['CLAY_WORK'].split('/'))) if 'CLAY_WORK' in os.environ else None
_count = [0]
def prebake(n=4):
    if WORK: return
    ps = [subprocess.Popen([sys.executable, *sys.argv], env={**os.environ, 'CLAY_WORK': f'{i}/{n}', 'OMP_NUM_THREADS': '1', 'OPENBLAS_NUM_THREADS': '1'}, stdout=subprocess.DEVNULL) for i in range(n)]
    for q in ps: q.wait()
def worker_done():
    if WORK: sys.stdout.flush(); os._exit(0)

class Part:
    """Кусок модели одного цвета палитры."""
    def __init__(s, f, lo, hi, tris, pal, h=0.012, sharp=None, tag=None):
        s.f, s.pal, s.tag, s.sharp = f, pal, tag, sharp
        probe = np.random.RandomState(7).uniform(V(*lo), V(*hi), (6000, 3))
        key = hashlib.md5(np.round(f(probe), 6).tobytes() + repr((tuple(map(float, lo)), tuple(map(float, hi)), tris, h, 3)).encode()).hexdigest()
        path = f'{CACHE}/{key}.npz'; _count[0] += 1
        if os.path.exists(path):
            z = np.load(path); s.v, s.t, s.n, s.curv = z['v'], z['t'], z['n'], z['curv']
        elif WORK and _count[0] % WORK[1] != WORK[0]:
            s.v, s.t, s.n, s.curv = np.zeros((1, 3)), np.zeros((0, 3), int), V(0, 0, 1)[None], np.zeros(1)
        else:
            s._sculpt(f, lo, hi, tris, h); tmp = f'{path}.{os.getpid()}.npz'; np.savez(tmp, v=s.v, t=s.t, n=s.n, curv=s.curv); os.replace(tmp, path)
        s.ao = np.ones(len(s.v)); s.mask = np.zeros(len(s.v)); s.uv2 = np.zeros((len(s.v), 2)); s.col = None

    def _sculpt(s, f, lo, hi, tris, h):
        v, fc = _mesh(f, lo, hi, h)
        me = bpy.data.meshes.new('t'); me.from_pydata(v.tolist(), [], fc.tolist())
        ob = bpy.data.objects.new('t', me); bpy.context.scene.collection.objects.link(ob)
        if len(fc) > tris:
            m = ob.modifiers.new('d', 'DECIMATE'); m.ratio = tris / len(fc); m.use_collapse_triangulate = True
            dg = bpy.context.evaluated_depsgraph_get(); me2 = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
        else: me2 = me
        s.v = np.empty(len(me2.vertices) * 3); me2.vertices.foreach_get('co', s.v); s.v = s.v.reshape(-1, 3)
        me2.calc_loop_triangles()
        s.t = np.empty(len(me2.loop_triangles) * 3, int); me2.loop_triangles.foreach_get('vertices', s.t); s.t = s.t.reshape(-1, 3)
        bpy.data.objects.remove(ob)
        # упрощение сдвигает вершины: возвращаем на поверхность
        for _ in range(2):
            n = grad(f, s.v); s.v = s.v - n * np.clip(f(s.v), -h, h)[:, None]
        s.n = grad(f, s.v)
        # выпуклость: светлые рёбра и тёмные впадины, как в ручной росписи
        e = 0.014
        c = sum(f(s.v + V(*d) * e) + f(s.v - V(*d) * e) for d in ((1, 0, 0), (0, 1, 0), (0, 0, 1))) - 6 * f(s.v)
        s.curv = 0.5 + 0.5 * np.tanh(c / e * 1.1 - 0.12)

    def shade(s, world, reach=0.16, power=1.0):
        o = np.zeros(len(s.v)); w = 0
        for i in range(1, 7):
            h = reach * (i / 6) ** 1.4; k = 0.75 ** i
            o += np.clip(h - world(s.v + s.n * h), 0, h) / h * k; w += k
        s.ao = np.clip(1 - o / w * 1.25 * power, 0, 1)
        return s

def build(name, parts, colors=False):
    """Склеить части в один объект. UV0.x - номер цвета палитры, COLOR - затенение, рёбра, маска."""
    if WORK: return None
    v = np.concatenate([p.v for p in parts]); n = np.concatenate([p.n for p in parts])
    off = np.cumsum([0] + [len(p.v) for p in parts[:-1]])
    t = np.concatenate([p.t + o for p, o in zip(parts, off)])
    me = bpy.data.meshes.new(name); me.from_pydata(v.tolist(), [], t.tolist())
    li = np.empty(len(me.loops), int); me.loops.foreach_get('vertex_index', li)
    pal = np.concatenate([np.full(len(p.v), (p.pal + 0.5) / 16) for p in parts])
    uv = me.uv_layers.new(name='pal'); uv.data.foreach_set('uv', np.stack([pal, np.full(len(v), 0.5)], 1)[li].ravel())
    if any(p.uv2.any() for p in parts):
        u2 = np.concatenate([p.uv2 for p in parts]); uv = me.uv_layers.new(name='face'); uv.data.foreach_set('uv', u2[li].ravel())
    if colors: c = np.concatenate([np.c_[np.clip(p.col, 0, 1) ** (1 / 2.2), np.ones(len(p.v))] for p in parts])   # движок ждёт sRGB
    else: c = np.stack([np.concatenate([getattr(p, a) for p in parts]) for a in ('ao', 'curv', 'mask')] + [np.ones(len(v))], 1)
    ca = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', c.astype(np.float32).ravel())
    me.color_attributes.active_color = ca
    me.polygons.foreach_set('use_smooth', np.ones(len(me.polygons), bool))
    me.validate(clean_customdata=False)
    me.normals_split_custom_set_from_vertices(n.tolist())
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    print(f'{name:18s} {len(t):6d} треугольников')
    return ob
