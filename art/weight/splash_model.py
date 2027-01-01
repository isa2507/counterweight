"""Звонарь для заставки: модель и снимки под гравюру. python splash_model.py папка [доля размера]
Снимки: n - нормали, u - координата штриха, вид и номер вещи, l - свет с тенями."""
import bpy, sys, math, random
import numpy as np
from mathutils import Vector as V, Matrix as M, Euler
OUT, K = sys.argv[1], float(sys.argv[2]) if len(sys.argv) > 2 else 1.0
W, H, PX = 1860, 846, 200.0            # точек в единице мира
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
things = []
KIND = dict(metal=0, cloth=1, dark=2, eye=3, rope=4, bone=5)

def grid(f, nu, nv, kind, dens, mat=M.Identity(4), along=False, closed_u=False):
    """f(u,v) -> точка. Штрих бежит вдоль u, dens - сколько линий на всю v (или наоборот, если along)."""
    vs, uv = [], []
    for j in range(nv + 1):
        for i in range(nu + 1):
            vs.append(mat @ V(f(i / nu, j / nv))); uv.append((i / nu if along else j / nv) * dens)
    fs = [(j * (nu + 1) + i, j * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i) for j in range(nv) for i in range(nu)]
    me = bpy.data.meshes.new('m'); me.from_pydata(vs, [], fs)
    a = me.attributes.new('h', 'FLOAT', 'POINT'); a.data.foreach_set('value', uv)
    for p in me.polygons: p.use_smooth = True
    o = bpy.data.objects.new('o', me); sc.collection.objects.link(o)
    things.append((o, KIND[kind])); return o

def curve(pr, t):                       # гладкий профиль по точкам (Катмулл-Ром)
    n = len(pr) - 1; x = min(n - 1e-6, max(0, t * n)); i = int(x); f = x - i
    p = [V(pr[max(0, min(n, k))]) for k in (i - 1, i, i + 1, i + 2)]
    return .5 * ((2 * p[1]) + (-p[0] + p[2]) * f + (2 * p[0] - 5 * p[1] + 4 * p[2] - p[3]) * f * f + (-p[0] + 3 * p[1] - 3 * p[2] + p[3]) * f ** 3)

def lathe(pr, mat, kind='metal', dens=60, dent=0.0, seed=1):
    r_ = random.Random(seed); ds = [(r_.uniform(0, 6.28), r_.uniform(.15, .85), r_.uniform(.10, .22)) for _ in range(9)]
    def f(u, v):
        a = math.tau * u; p = curve([(x, z, 0) for x, z in pr], v); r, z = max(0.0, p.x), p.y
        for b, w, s in ds:
            d = ((math.remainder(a - b, math.tau)) ** 2 + ((v - w) * 2.2) ** 2) / (s * s)
            if d < 1: r -= dent * (1 - d) ** 2
        return (math.sin(a) * r, -math.cos(a) * r, z)
    return grid(f, 220, 130, kind, dens, mat)

def torus(R, r, mat, kind='metal', dens=10, flat=1.0, n=160):
    return grid(lambda u, v: ((R + r * math.cos(v * math.tau)) * math.sin(u * math.tau), -(R + r * math.cos(v * math.tau)) * math.cos(u * math.tau), r * flat * math.sin(v * math.tau)), n, 24, kind, dens, mat)

def tube(pts, r, kind='metal', dens=12, mat=M.Identity(4), nu=120, along=False, taper=None):
    P = [curve(pts, i / nu) for i in range(nu + 1)]; T = [(P[min(nu, i + 1)] - P[max(0, i - 1)]).normalized() for i in range(nu + 1)]
    up = V((0, 0, 1)) if abs(T[0].z) < .9 else V((1, 0, 0)); N = []
    for t in T: up = (up - t * up.dot(t)).normalized(); N.append(up.copy())
    def f(u, v):
        i = round(u * nu); rr = r * (taper(u) if taper else 1); return P[i] + (N[i] * math.cos(v * math.tau) + T[i].cross(N[i]) * math.sin(v * math.tau)) * rr
    return grid(f, nu, 20, kind, dens, mat, along)

def ball(c, r, kind='metal', dens=12, s=(1, 1, 1)):
    return grid(lambda u, v: (c[0] + r * s[0] * math.sin(u * math.tau) * math.sin(v * math.pi), c[1] - r * s[1] * math.cos(u * math.tau) * math.sin(v * math.pi), c[2] + r * s[2] * math.cos(v * math.pi)), 60, 40, kind, dens)

def chain(pts, L, r, n):                 # звенья по кривой, через одно повёрнуты на четверть
    fine = [curve(pts, i / 600) for i in range(601)]; run = [0.0]      # звенья через равные куски пути
    for a, b in zip(fine, fine[1:]): run.append(run[-1] + (b - a).length)
    print('звено через', run[-1] / n)
    for k in range(n):
        t = min(range(601), key=lambda i: abs(run[i] - run[-1] * (k + .5) / n)) / 600; c = curve(pts, t); d = (curve(pts, min(1, t + .02)) - curve(pts, max(0, t - .02))).normalized()
        q = d.to_track_quat('X', 'Y').to_matrix().to_4x4() @ M.Rotation(math.radians(34 if k % 2 else 124), 4, 'X')
        a, b = L * .5, L * .31
        def ring(u, v, a=a, b=b):
            w = u * math.tau; cx, cy = math.cos(w), math.sin(w); x = math.copysign(abs(cx) ** .8, cx) * a; y = math.copysign(abs(cy) ** .8, cy) * b
            nx, ny = V((cx / a, cy / b)).normalized(); rr = r * (1 + .10 * math.cos(2 * w))
            return (x + nx * rr * math.cos(v * math.tau), y + ny * rr * math.cos(v * math.tau), rr * math.sin(v * math.tau))
        grid(ring, 90, 22, 'metal', 11, M.Translation(c) @ q)

def at(px, py, y=0.0): return V(((px - W / 2) / PX, y, (H / 2 - py) / PX))

# --- голова: колокол с прорезью, наклонён вперёд и влево
BELL = [(1.02, 0), (1.03, .05), (.99, .12), (.90, .24), (.80, .42), (.745, .62), (.72, .82), (.695, .98), (.63, 1.12), (.50, 1.24), (.30, 1.32), (.02, 1.345)]
S = 1.50
HEAD = M.Translation(at(1318, 574, -.35)) @ Euler((math.radians(13), math.radians(-11), 0), 'XYZ').to_matrix().to_4x4() @ M.Rotation(math.radians(-37), 4, 'Z') @ M.Scale(S, 4)
def rad(z):
    for a, b in zip(BELL, BELL[1:]):
        if a[1] <= z <= b[1]: return a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1])
    return .7
lathe(BELL, HEAD, dens=74, dent=.022, seed=5)
lathe([(1.0, .02), (.80, .30), (.70, .60)], HEAD @ M.Scale(.955, 4), 'dark', 5)
for z, r in ((.045, .062), (.245, .026), (.30, .020), (.90, .030), (.965, .020)): torus(rad(z) + r * .15, r, HEAD @ M.Translation((0, 0, z)), dens=8 if r > .05 else 4)
for i in range(18):                     # заклёпки по нижнему ободу
    a = math.tau * (i + .3) / 18; z = .165; R = rad(z) + .008
    ball(HEAD @ V((math.sin(a) * R, -math.cos(a) * R, z)), .036 * S, dens=7)
def patch(a0, a1, z0, z1, lift, kind, dens, n=40):
    return grid(lambda u, v: HEAD @ V(((rad(z0 + (z1 - z0) * v) + lift) * math.sin(a0 + (a1 - a0) * u), -(rad(z0 + (z1 - z0) * v) + lift) * math.cos(a0 + (a1 - a0) * u), z0 + (z1 - z0) * v)), n, 8, kind, dens)
patch(-.66, .66, .47, .735, .004, 'dark', 3)
for z in (.755, .455): patch(-.72, .72, z - .022, z + .022, .034, 'metal', 4)
for s_ in (-1, 1): patch(s_ * .69 - .035, s_ * .69 + .035, .45, .76, .034, 'metal', 9)
for q in (-1, 1):                       # глаза: узкие щели, наружный край выше
    def eye(u, v, q=q):
        a = q * (.10 + .40 * u); w = .040 * math.sin(math.pi * min(1, u * .94 + .03)) ** .6; z = .585 + .045 * u + (v * 2 - 1) * w; return HEAD @ V(((rad(.6) + .022) * math.sin(a), -(rad(.6) + .022) * math.cos(a), z))
    grid(eye, 30, 6, 'eye', 1)
# ушко сверху
cyl = lathe([(.27, 0), (.28, .05), (.22, .10), (.15, .13), (.02, .14)], HEAD @ M.Translation((0, 0, 1.30)), dens=12)
torus(.185, .068, HEAD @ M.Translation((0, 0, 1.56)) @ M.Rotation(math.radians(58), 4, 'Z') @ M.Rotation(math.pi / 2, 4, 'X'), dens=11)
# трещина на колоколе
cr = [(.95, .06), (.84, .26), (1.02, .40), (.90, .58), (1.06, .74), (.96, .93)]
tube([HEAD @ V(((rad(z) + .004) * math.sin(a), -(rad(z) + .004) * math.cos(a), z)) for a, z in cr], .034 * S, 'dark', 2, taper=lambda u: (1.05 - u) * (1 + .25 * math.sin(u * 40)))
tube([HEAD @ V(((rad(z) + .004) * math.sin(a), -(rad(z) + .004) * math.cos(a), z)) for a, z in ((1.02, .40), (1.20, .47), (1.27, .60))], .020 * S, 'dark', 2, taper=lambda u: 1.05 - u)

# --- тело: платок на шее, ряса, костяное плечо
def scarf(c, R, r, tilt, seed):
    rr = random.Random(seed); ph = [rr.uniform(0, 6.28) for _ in range(4)]
    mat = M.Translation(c) @ Euler((math.radians(tilt[0]), math.radians(tilt[1]), 0)).to_matrix().to_4x4()
    def f(u, v):
        a = u * math.tau; b = v * math.tau; k = r * (1 + .20 * math.sin(3 * a + ph[0] + 1.3 * b) + .13 * math.sin(7 * a + ph[1] + 2 * b))
        return ((R + k * math.cos(b)) * math.sin(a), -(R * .92 + k * math.cos(b)) * math.cos(a), k * .86 * math.sin(b) + .08 * math.sin(2 * a + ph[2]))
    grid(f, 260, 40, 'cloth', 15, mat)
scarf(at(1368, 622, .05), 1.02, .36, (10, -6), 3); scarf(at(1400, 690, .0), 1.26, .36, (8, -2), 8)
def robe(u, v):                         # плечи и грудь, складки расходятся от шеи
    a = -math.pi * .62 + u * math.pi * 1.24; r = 1.0 + 1.75 * v ** .62; fold = .075 * math.sin(a * 11 + 3 * v + 1.5 * math.sin(a * 3)) * min(1, v * 2.5)
    return at(1440, 690, .55) + V((math.sin(a) * (r * 1.12 + fold), -math.cos(a) * (r * .62 + fold), -.25 - 2.3 * v ** 1.5 + .25 * (1 - abs(math.sin(a)))))
grid(robe, 260, 90, 'cloth', 62, along=True)
# плечо: костяной шар с чёрным отверстием, как у бойца в игре, и кованый обод
SH = M.Translation(at(1772, 792, -.30)) @ Euler((math.radians(20), math.radians(24), 0)).to_matrix().to_4x4()
R_ = 1.34
grid(lambda u, v: SH @ V((R_ * math.sin(v * 2.5) * math.sin(u * math.tau), -R_ * math.sin(v * 2.5) * math.cos(u * math.tau), R_ * math.cos(v * 2.5))), 200, 120, 'bone', 92)
def spot(a, b, r):                      # круг на шаре вокруг направления a (вбок), b (вверх)
    d = V((math.sin(a) * math.cos(b), -math.cos(a) * math.cos(b), math.sin(b))); q = d.to_track_quat('Z', 'Y').to_matrix().to_4x4()
    return SH @ q, r
q, r = spot(-.42, .36, .30)
grid(lambda u, v: q @ V((r * v * math.sin(u * math.tau), r * v * math.cos(u * math.tau), math.sqrt(R_ ** 2 - (r * v) ** 2) + .012)), 60, 8, 'dark', 2)
torus(r, .045, q @ M.Translation((0, 0, math.sqrt(R_ ** 2 - r * r))), 'bone', 6)
torus(R_ * .985, .085, SH @ M.Translation((0, 0, -.42)), dens=9)
# верёвка через плечо
for dz in (0, .15): tube([at(1120, 860, -1.45 - dz * .2) + V((0, 0, dz * 1.1)), at(1230, 815, -1.62) + V((0, 0, dz)), at(1390, 790, -1.72) + V((0, 0, dz)), at(1560, 835, -1.55) + V((0, 0, dz))], .075, 'rope', 46, along=True)

# --- цепь через плечо к ядру
chain([at(1905, 400, -1.3), at(1790, 420, -2.2), at(1670, 530, -2.6), at(1540, 660, -2.8), at(1390, 742, -2.9), at(1225, 764, -2.95), at(1060, 742, -3.0), at(920, 704, -3.0), at(802, 676, -2.9)], .80, .108, 12)

# --- ядро: колокол на цепи, лежит боком
SB = 1.42
BALL = M.Translation(at(470, 905, -2.6)) @ Euler((math.radians(-16), math.radians(52), 0)).to_matrix().to_4x4() @ M.Rotation(.5, 4, 'Z') @ M.Scale(SB, 4)
lathe(BELL, BALL, dens=62, dent=.03, seed=11)
for z, r in ((.045, .066), (.245, .028), (.90, .032), (.965, .022)): torus(rad(z) + r * .15, r, BALL @ M.Translation((0, 0, z)), dens=8 if r > .05 else 4)
lathe([(.27, 0), (.28, .05), (.22, .10), (.15, .13), (.02, .14)], BALL @ M.Translation((0, 0, 1.30)), dens=12)
torus(.20, .070, BALL @ M.Translation((0, 0, 1.56)) @ M.Rotation(1.2, 4, 'Z') @ M.Rotation(math.pi / 2, 4, 'X'), dens=11)

# --- съёмка
cam = bpy.data.cameras.new('c'); cam.type = 'PERSP'; co = bpy.data.objects.new('c', cam); sc.collection.objects.link(co); sc.camera = co
D = 26.0; co.location = (0, -D, 0); co.rotation_euler = (math.pi / 2, 0, 0); cam.sensor_width = 36; cam.lens = 36 * D / (W / PX); cam.clip_end = 100
sc.render.resolution_x, sc.render.resolution_y = int(W * K), int(H * K); sc.render.resolution_percentage = 100
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.use_denoising = False; sc.render.film_transparent = True
sc.view_settings.view_transform = 'Raw'; sc.render.image_settings.file_format = 'OPEN_EXR'; sc.render.image_settings.color_depth = '32'
for a, e, s in (((52, 0, -58), 3.3, 1.5),):
    l = bpy.data.lights.new('s', 'SUN'); l.energy = e; l.angle = math.radians(s); lo = bpy.data.objects.new('s', l); lo.rotation_euler = [math.radians(x) for x in a]; sc.collection.objects.link(lo)
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[1].default_value = 0.0
def mat(kind, what, n):
    m = bpy.data.materials.new('m'); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); out = t.nodes.new('ShaderNodeOutputMaterial')
    if what == 'l': s = t.nodes.new('ShaderNodeBsdfDiffuse'); s.inputs[0].default_value = (.8, .8, .8, 1)
    else:
        s = t.nodes.new('ShaderNodeEmission')
        if what == 'n':
            g = t.nodes.new('ShaderNodeNewGeometry'); x = t.nodes.new('ShaderNodeVectorMath'); x.operation = 'MULTIPLY_ADD'; x.inputs[1].default_value = (.5,) * 3; x.inputs[2].default_value = (.5,) * 3
            t.links.new(g.outputs['Normal'], x.inputs[0]); t.links.new(x.outputs[0], s.inputs[0])
        else:
            a = t.nodes.new('ShaderNodeAttribute'); a.attribute_name = 'h'; c = t.nodes.new('ShaderNodeCombineXYZ'); c.inputs[1].default_value = kind; c.inputs[2].default_value = n
            t.links.new(a.outputs['Fac'], c.inputs[0]); t.links.new(c.outputs[0], s.inputs[0])
    t.links.new(s.outputs[0], out.inputs[0]); return m
for what in 'nul':
    for n, (o, k) in enumerate(things): o.data.materials.clear(); o.data.materials.append(mat(k, what, n + 1))
    sc.cycles.samples = 24 if what == 'l' else 1; sc.cycles.filter_width = .01 if what != 'l' else 1.5; sc.cycles.max_bounces = 0
    sc.render.filepath = OUT + '/' + what + '.exr'; bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(OUT + '/' + what + '.exr'); im.colorspace_settings.name = 'Non-Color'; a = np.empty(len(im.pixels), np.float32); im.pixels.foreach_get(a)
    np.save(OUT + '/' + what + '.npy', a.reshape(im.size[1], im.size[0], 4)[::-1])
