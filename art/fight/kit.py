"""Общее для образца v3: материалы, свет, камера. Ось Z вверх, зритель смотрит с -Y.
Клетка: 1 по X и DEEP по Y, тогда с игровой камеры она квадратная."""
import bpy, math, os, sys, random, numpy as np
from mathutils import Vector, Matrix
PITCH = math.radians(52); SINP, COSP = math.sin(PITCH), math.cos(PITCH); DEEP = 1.0 / SINP
HERE = os.path.dirname(os.path.abspath(__file__))
CACHE = os.path.expanduser('~/.cache/impulse-fight'); os.makedirs(CACHE, exist_ok=True)

def fresh():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'
    sc.cycles.use_denoising = True; sc.cycles.denoiser = 'OPENIMAGEDENOISE'
    sc.cycles.max_bounces = 5; sc.cycles.caustics_reflective = sc.cycles.caustics_refractive = False
    sc.view_settings.view_transform = 'Standard'; sc.render.film_transparent = True
    sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'
    return sc

def hexc(h, a=1.0):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple((x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) for x in c) + (a,)

# ---------- материалы ----------
class Mat:
    def __init__(s, name):
        s.m = bpy.data.materials.new(name); s.m.use_nodes = True; s.t = s.m.node_tree; s.t.nodes.clear()
        s.out = s.n('ShaderNodeOutputMaterial')
    def n(s, kind, **kw):
        q = s.t.nodes.new(kind)
        for k, v in kw.items():
            if k.startswith('i_'):
                key = k[2:]; q.inputs[int(key) if key.isdigit() else key.replace('_', ' ')].default_value = v
            else: setattr(q, k, v)
        return q
    def l(s, a, b): s.t.links.new(a, b)
    def math(s, op, a, b=0.0, c=None, clamp=False):
        q = s.n('ShaderNodeMath', operation=op, use_clamp=clamp)
        for i, v in enumerate((a, b) if c is None else (a, b, c)):
            if hasattr(v, 'links'): s.l(v, q.inputs[i])
            else: q.inputs[i].default_value = v
        return q.outputs[0]
    def mix(s, f, a, b, mode='MIX'):
        q = s.n('ShaderNodeMix', data_type='RGBA', blend_type=mode)
        for i, v in ((0, f), (6, a), (7, b)):
            if hasattr(v, 'links'): s.l(v, q.inputs[i])
            else: q.inputs[i].default_value = v
        return q.outputs[2]
    def ramp(s, f, stops, mode='LINEAR'):
        q = s.n('ShaderNodeValToRGB'); e = q.color_ramp.elements; q.color_ramp.interpolation = mode
        while len(e) < len(stops): e.new(0.5)
        for el, (p, c) in zip(e, stops): el.position = p; el.color = hexc(c) if isinstance(c, str) else (c, c, c, 1)
        s.l(f, q.inputs[0]); return q.outputs[0]
    def coord(s, scale=(1, 1, 1), kind='Object', loc=None):
        tc = s.n('ShaderNodeTexCoord'); mp = s.n('ShaderNodeMapping'); mp.inputs['Scale'].default_value = scale
        s.l(tc.outputs[kind], mp.inputs[0])
        if loc is not None: s.l(loc, mp.inputs['Location'])
        return mp.outputs[0]
    def noise(s, vec, scale=5.0, detail=3.0, rough=0.5, dist=0.0):
        q = s.n('ShaderNodeTexNoise'); q.inputs['Scale'].default_value = scale; q.inputs['Detail'].default_value = detail
        q.inputs['Roughness'].default_value = rough; q.inputs['Distortion'].default_value = dist; s.l(vec, q.inputs['Vector']); return q.outputs['Fac']
    def seed(s):
        """Сдвиг текстуры, свой у каждого предмета."""
        o = s.n('ShaderNodeObjectInfo'); q = s.n('ShaderNodeCombineXYZ')
        for i, k in enumerate((37.0, 91.0, 53.0)): s.l(s.math('MULTIPLY', o.outputs['Random'], k), q.inputs[i])
        return q.outputs[0]
    def rnd(s): return s.n('ShaderNodeObjectInfo').outputs['Random']
    def edge(s, r=0.03, gain=6.0):
        """1 на рёбрах: там краска стёрта и ловит свет."""
        b = s.n('ShaderNodeBevel', samples=6); b.inputs[0].default_value = r; g = s.n('ShaderNodeNewGeometry')
        d = s.n('ShaderNodeVectorMath', operation='DOT_PRODUCT'); s.l(b.outputs[0], d.inputs[0]); s.l(g.outputs['Normal'], d.inputs[1])
        return s.math('MULTIPLY', s.math('SUBTRACT', 1.0, d.outputs['Value']), gain, clamp=True)
    def ao(s, dist=0.25, lo=0.25, hi=0.85):
        a = s.n('ShaderNodeAmbientOcclusion', samples=8); a.inputs['Distance'].default_value = dist
        q = s.n('ShaderNodeMapRange', clamp=True); s.l(a.outputs['AO'], q.inputs[0]); q.inputs[1].default_value = lo; q.inputs[2].default_value = hi; return q.outputs[0]
    def bump(s, h, k=0.3, dist=0.02):
        b = s.n('ShaderNodeBump'); b.inputs['Strength'].default_value = k; b.inputs['Distance'].default_value = dist; s.l(h, b.inputs['Height']); return b.outputs[0]
    def pbr(s, col, rough=0.5, metal=0.0, normal=None, coat=0.0, coat_r=0.1, emit=None, power=1.0, sheen=0.0, sss=0.0, spec=0.5, trans=0.0):
        p = s.n('ShaderNodeBsdfPrincipled')
        def put(k, v):
            if hasattr(v, 'links'): s.l(v, p.inputs[k])
            else: p.inputs[k].default_value = v
        put('Base Color', col); put('Roughness', rough); put('Metallic', metal); put('Specular IOR Level', spec); put('Coat Weight', coat); put('Coat Roughness', coat_r)
        put('Sheen Weight', sheen); put('Transmission Weight', trans)
        if sss: put('Subsurface Weight', sss); put('Subsurface Radius', (0.12, 0.05, 0.03)); put('Subsurface Scale', 0.6)
        if normal is not None: s.l(normal, p.inputs['Normal'])
        if emit is not None: put('Emission Color', emit); put('Emission Strength', power)
        s.l(p.outputs[0], s.out.inputs[0]); s.p = p; return s.m

def wood(name='wood', tone=('6b2f16', 'b45f26', 'd98a3c', 'f0b05c'), axis=0, figure=None):
    m = Mat(name); sc = [4.5, 4.5, 4.5]; sc[axis] = 0.55
    v = m.coord(sc, loc=m.seed())
    ring = m.noise(v, 1.7, 2.0, 0.45, 1.4); fine = m.noise(m.coord([x * 3.2 for x in sc], loc=m.seed()), 3.0, 3.0, 0.6)
    g = m.math('FRACT', m.math('MULTIPLY', ring, 7.0)); g = m.math('ADD', m.math('MULTIPLY', g, 0.62), m.math('MULTIPLY', fine, 0.42))
    c = m.ramp(g, [(0.05, tone[0]), (0.28, tone[1]), (0.62, tone[2]), (0.95, tone[3])])
    c = m.mix(m.math('MULTIPLY', m.math('SUBTRACT', m.rnd(), 0.35), 0.55, clamp=True), c, hexc(tone[0]), 'MIX')
    ed = m.math('MULTIPLY', m.edge(0.035, 7.0), m.ramp(m.noise(m.coord((9, 9, 9)), 1.0, 2.0), [(0.35, 0.25), (0.6, 1.0)]))
    c = m.mix(m.math('MULTIPLY', ed, 0.75, clamp=True), c, hexc('ffd694'))
    c = m.mix(m.ao(0.10, 0.25, 0.80), m.mix(1.0, c, hexc('5a2433'), 'MULTIPLY'), c)
    if figure:                                            # фигура Лихтенберга выжжена по верху
        im = m.n('ShaderNodeTexImage', interpolation='Linear', extension='CLIP'); im.image = figure; im.image.colorspace_settings.name = 'Non-Color'
        uv = m.n('ShaderNodeUVMap', uv_map='fig'); m.l(uv.outputs[0], im.inputs[0]); m.fig = im.outputs[0]
        c = m.mix(m.math('MULTIPLY', m.math('POWER', im.outputs[0], 0.7), 0.95, clamp=True), c, hexc('2a0f14'))
    return m, m.pbr(c, 0.52, normal=m.bump(g, 0.35, 0.02), spec=0.35)

def iron(name='iron', col='4a4e63', hi='c9d2ea', rough=0.36):
    m = Mat(name); n = m.noise(m.coord((3, 3, 3), loc=m.seed()), 4.0, 4.0, 0.6)
    c = m.mix(m.ramp(n, [(0.35, 0.0), (0.7, 1.0)]), hexc(col), m.mix(0.35, hexc(col), hexc(hi)))
    c = m.mix(m.edge(0.025, 7.0), c, hexc(hi)); c = m.mix(m.ao(0.10, 0.2, 0.8), hexc('15131f'), c)
    return m.pbr(c, m.ramp(n, [(0.3, rough - 0.08), (0.7, rough + 0.14)]), 0.85, m.bump(n, 0.15, 0.01))

def copper(name='copper', patina=0.0, rough=0.24, dull=0.0):
    m = Mat(name); n = m.noise(m.coord((2, 2, 2), 'Object'), 4.0, 4.0, 0.62)
    c = m.mix(n, hexc('a63f16'), hexc('ff9a4c')); c = m.mix(m.edge(0.02, 6.0), c, hexc('ffd0a0'))
    if dull: c = m.mix(dull, c, hexc('3b2a33'))
    a = m.ao(0.07, 0.3, 0.85); met = 1.0; r = rough
    if patina:
        k = m.math('MULTIPLY', m.math('ADD', m.ramp(n, [(0.42, 0.0), (0.62, 1.0)]), m.math('SUBTRACT', 1.0, a)), patina, clamp=True)
        c = m.mix(k, c, hexc('3fa58e')); met = m.math('SUBTRACT', 1.0, k); r = m.math('ADD', rough, m.math('MULTIPLY', k, 0.45))
    c = m.mix(a, m.mix(1.0, c, hexc('53212c'), 'MULTIPLY'), c)
    return m.pbr(c, r, met, m.bump(n, 0.10, 0.01))

def glaze(name, base, pool, rim, z0, z1, gloss=0.10):
    """Глазурь: в углублениях темнее, на рёбрах стекает и светлеет."""
    m = Mat(name); a = m.ao(0.13, 0.35, 0.95); n = m.noise(m.coord((1, 1, 1), loc=m.seed()), 3.0, 3.0, 0.5)
    c = m.mix(m.ramp(n, [(0.3, 0.0), (0.7, 1.0)]), hexc(base), m.mix(0.25, hexc(base), hexc(rim)))
    c = m.mix(a, hexc(pool), c); c = m.mix(m.math('MULTIPLY', m.edge(0.03, 5.0), 0.8), c, hexc(rim))
    return m.pbr(c, 0.30, normal=m.bump(m.noise(m.coord((1, 1, 1), loc=m.seed()), 9.0, 1.0), 0.05, 0.02), coat=1.0, coat_r=gloss)

def plain(name, col, rough=0.5, metal=0.0, **kw):
    m = Mat(name); c = m.mix(m.ao(0.12, 0.2, 0.85), m.mix(1.0, hexc(col), hexc('4a3a5e'), 'MULTIPLY'), hexc(col)); return m.pbr(c, rough, metal, **kw)

def emit(name, col=(1, 1, 1, 1), power=1.0):
    m = Mat(name); e = m.n('ShaderNodeEmission'); e.inputs[0].default_value = col; e.inputs[1].default_value = power; m.l(e.outputs[0], m.out.inputs[0]); return m.m

# ---------- формы ----------
def mesh(name, verts, faces, mat=None, smooth=True, bevel=0.0, seg=2, angle=35, loc=(0, 0, 0), rot=(0, 0, 0)):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in verts], [], [tuple(f) for f in faces]); me.update()
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob); ob.location = loc; ob.rotation_euler = [math.radians(a) for a in rot]
    if mat: me.materials.append(mat)
    if bevel:
        b = ob.modifiers.new('b', 'BEVEL'); b.width = bevel; b.segments = seg; b.limit_method = 'ANGLE'; b.angle_limit = math.radians(angle); b.harden_normals = True
    for p in me.polygons: p.use_smooth = smooth
    return ob

def block(name, size, loc=(0, 0, 0), mat=None, bevel=0.02, rot=(0, 0, 0), seg=2, taper=1.0):
    x, y, z = (s / 2 for s in size); t = taper
    v = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z), (-x * t, -y * t, z), (x * t, -y * t, z), (x * t, y * t, z), (-x * t, y * t, z)]
    return mesh(name, v, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], mat, True, bevel, seg, 30, loc, rot)

def turn(name, prof, mat=None, n=40, sq=2.0, scale=(1, 1), loc=(0, 0, 0), rot=(0, 0, 0)):
    """Тело вращения; sq > 2 - сечение ближе к скруглённому квадрату."""
    v, f = [], []
    for r, z in prof:
        for i in range(n):
            a = 2 * math.pi * i / n; c, s = math.cos(a), math.sin(a); k = (abs(c) ** sq + abs(s) ** sq) ** (-1 / sq)
            v.append((r * c * k * scale[0], r * s * k * scale[1], z))
    for j in range(len(prof) - 1):
        for i in range(n): f.append((j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i))
    f.append(tuple(range((len(prof) - 1) * n, len(prof) * n)))
    return mesh(name, v, f, mat, loc=loc, rot=rot)

def tube(name, pts, r, mat=None, n=8, closed=False, loc=(0, 0, 0)):
    P = [Vector(p) for p in pts]; v, f = [], []; N = len(P)
    for i, p in enumerate(P):
        d = (P[(i + 1) % N] - P[i - 1]) if closed or 0 < i < N - 1 else (P[1] - P[0] if i == 0 else P[-1] - P[-2]); d.normalize()
        a = d.cross(Vector((0, 0, 1))); a = a.normalized() if a.length > 1e-4 else Vector((1, 0, 0)); b = d.cross(a)
        rr = r[i] if hasattr(r, '__len__') else r
        for k in range(n): t = 2 * math.pi * k / n; v.append(p + (a * math.cos(t) + b * math.sin(t)) * rr)
    for i in range(N if closed else N - 1):
        for k in range(n): f.append((i * n + k, i * n + (k + 1) % n, ((i + 1) % N) * n + (k + 1) % n, ((i + 1) % N) * n + k))
    return mesh(name, v, f, mat, loc=loc)

def join_uv(ob, name='fig', size=1.0):
    """Развёртка сверху, по миру."""
    me = ob.data; uv = me.uv_layers.new(name=name); M = ob.matrix_basis
    for l in me.loops:
        p = M @ me.vertices[l.vertex_index].co; uv.data[l.index].uv = (p.x / size + 0.5, p.y / (size * DEEP) + 0.5)

# ---------- свет и камера ----------
def area(name, loc, look, size, power, col=(1, 1, 1), spec=True):
    l = bpy.data.lights.new(name, 'AREA'); l.shape = 'RECTANGLE'; l.size, l.size_y = size; l.energy = power; l.color = col
    o = bpy.data.objects.new(name, l); bpy.context.scene.collection.objects.link(o); o.location = loc
    o.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler(); o.visible_camera = False; return o

def sun_dir(): return Vector((-0.78, 0.18, 1.0)).normalized()       # откуда светит: слева, чуть сзади, сверху
def studio(sky=1.0):
    sc = bpy.context.scene
    w = bpy.data.worlds.new('w'); w.use_nodes = True; sc.world = w; t = w.node_tree; bg = t.nodes['Background']
    tc = t.nodes.new('ShaderNodeTexCoord'); sp = t.nodes.new('ShaderNodeSeparateXYZ'); r = t.nodes.new('ShaderNodeValToRGB'); mr = t.nodes.new('ShaderNodeMapRange')
    mr.inputs[1].default_value = -1; e = r.color_ramp.elements; e[0].position = 0.35; e[0].color = hexc('2b2350'); e[1].position = 1.0; e[1].color = hexc('9fc0ff')
    q = e.new(0.52); q.color = hexc('5d6fc4')
    t.links.new(tc.outputs['Generated'], sp.inputs[0]); t.links.new(sp.outputs[2], mr.inputs[0]); t.links.new(mr.outputs[0], r.inputs[0]); t.links.new(r.outputs[0], bg.inputs[0]); bg.inputs[1].default_value = 0.72 * sky
    l = bpy.data.lights.new('sun', 'SUN'); l.energy = 4.6; l.angle = math.radians(9); l.color = (1.0, 0.90, 0.74)
    o = bpy.data.objects.new('sun', l); sc.collection.objects.link(o); o.rotation_euler = sun_dir().to_track_quat('Z', 'Y').to_euler()
    f = bpy.data.lights.new('fill', 'SUN'); f.energy = 1.05; f.angle = math.radians(60); f.color = (1.0, 0.93, 0.88)
    o = bpy.data.objects.new('fill', f); sc.collection.objects.link(o); o.rotation_euler = Vector((-0.35, -1.0, 0.75)).normalized().to_track_quat('Z', 'Y').to_euler()
    # «окно» для бликов на глазури, меди и линзах
    k = area('window', (-3.4, -1.2, 5.2), (0, 0, 0.3), (2.0, 1.3), 150, (1.0, 0.97, 0.92)); k.visible_diffuse = False
    k = area('rim', (3.5, 5.0, 2.2), (0, 0, 0.3), (4.0, 1.2), 120, (0.45, 0.72, 1.0)); k.visible_diffuse = True

def camera(cx=0.0, cy=0.0, w=1.0, h=1.0, px=192):
    """Кадр w на h клеток, центр в экранных координатах (cx, cy)."""
    sc = bpy.context.scene; co = sc.camera
    if co is None:
        c = bpy.data.cameras.new('cam'); c.type = 'ORTHO'; co = bpy.data.objects.new('cam', c); sc.collection.objects.link(co); sc.camera = co
    co.data.sensor_fit = 'HORIZONTAL'; co.data.ortho_scale = w; co.data.clip_end = 200; co.rotation_euler = (math.pi / 2 - PITCH, 0, 0)
    up = Vector((0, SINP, COSP)); back = Vector((0, -COSP, SINP)); co.location = Vector((cx, 0, 0)) + up * cy + back * 40
    sc.render.resolution_x = round(w * px); sc.render.resolution_y = round(h * px); sc.render.resolution_percentage = 100

def shoot(path, spp=96):
    sc = bpy.context.scene; sc.cycles.samples = spp; sc.render.filepath = path; bpy.ops.render.render(write_still=True)
