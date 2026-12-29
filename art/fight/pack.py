"""Собирает слои в атласы и пишет простые сетки с развёрткой «как видит камера».
Выход: assets/fight/color.webp, light.webp, shade.webp, matcap.webp, sky.webp, shapes.json"""
import sys, json, glob; sys.path.insert(0, __file__.rsplit('/', 1)[0])
from props import *
from bake import SPR, SHADOW, OUT, PX, SPX
from PIL import Image, ImageFilter
from scipy.ndimage import distance_transform_edt, gaussian_filter
DST = os.path.join(HERE, '..', '..', 'assets', 'fight'); os.makedirs(DST, exist_ok=True)
def load(n): return np.asarray(Image.open(f'{OUT}/{n}.png').convert('RGBA'), np.float32) / 255
def bleed(a):
    """Продлить цвет за край силуэта, чтобы на границе не было каймы."""
    m = a[..., 3] > 0.97; i = distance_transform_edt(~m, return_distances=False, return_indices=True); return a[i[0], i[1], :3]
lum = lambda a: a[..., :3] @ np.array([.3, .55, .15], np.float32)

# ---------- раскладка ----------
A = 1100; pos, x, y, row = {}, 0, 0, 0
for n in sorted(SPR, key=lambda k: -SPR[k][4]):
    w, h = round(SPR[n][3] * PX), round(SPR[n][4] * PX)
    if x + w > A: x, y, row = 0, y + row + 4, 0
    pos[n] = (x, y, w, h); x += w + 4; row = max(row, h)
os.system(f'{sys.executable} {HERE}/fx.py'); print('атлас занят до', y + row, 'из', A); assert y + row <= A
col = np.zeros((A, A, 3), np.float32); lit = np.zeros((A, A, 4), np.float32)
for n, (x, y, w, h) in pos.items():
    src = load(n + '_col'); src[..., :3] *= 0.86 if n == 'wall' else 1; col[y:y + h, x:x + w] = bleed(src); al = src
    if n.startswith('floor'):
        b = n[:-1] + '0'
        for c, k in enumerate('hv'): lit[y:y + h, x:x + w, c] = lum(bleed(load(f'{b}_{k}')))
    elif not n.startswith('item'):
        for c, k in enumerate('LRF'): lit[y:y + h, x:x + w, c] = lum(bleed(load(f'{n}_{k}')))
        if n != 'wall': lit[y:y + h, x:x + w, 3] = lum(bleed(load(f'{n}_hot')))
save = lambda a, n, q=93: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(f'{DST}/{n}.webp', quality=q, method=6, exact=True)
save(col, 'color'); save(lit[..., :3], 'light'); save(lit[..., 3], 'glow')
# тени: пять видов, плюс след разряда
sh = [np.asarray(Image.open(f'{OUT}/{n}_shadow.png').convert('RGBA'), np.float32)[..., 3] / 255 for n in ('crate0', 'wall', 'coil', 'item0', 'hero')]; sh.append(sh[0] * 0)
hh, ww = sh[0].shape
for a in sh: a *= np.clip(np.minimum.reduce([*np.meshgrid(np.minimum(np.arange(ww), ww - 1 - np.arange(ww)), np.minimum(np.arange(hh), hh - 1 - np.arange(hh)))]) / 10, 0, 1)
save(np.vstack([np.hstack(sh[:3]), np.hstack(sh[3:])]), 'shade')
figs = [np.asarray(Image.open(f'{CACHE}/fig{i}.png').resize((256, 256), 1), np.float32) / 255 for i in range(3)]; save(np.dstack(figs), 'scorch')
S = 256; mc = np.zeros((S * 2, S * 4, 4), np.float32)
for i in range(8):
    d, s = load(f'mat{i}_d'), load(f'mat{i}_s'); yy, xx = (i // 4) * S, (i % 4) * S; mc[yy:yy + S, xx:xx + S, :3] = bleed(d); mc[yy:yy + S, xx:xx + S, 3] = lum(bleed(s))
save(mc[..., :3], 'matcap', 96); save(mc[..., 3], 'matspec', 96)

# ---------- простые сетки ----------
fresh(); shapes = {}
def export(n, obs, cull=True, pieces=None):
    r = SPR[n][1:]; px, py, pw, ph = pos[n]; dg = bpy.context.evaluated_depsgraph_get(); V, U, N, I, C, P = [], [], [], [], [], []; eye = Vector((0, -COSP, SINP))
    gap = 1.034 if n.startswith('floor') else 1.0         # плиты встык: просвет между ними уже нарисован
    for oi, o in enumerate(obs):
        ev = o.evaluated_get(dg); me = ev.to_mesh(); me.calc_loop_triangles(); M = o.matrix_world; nm = M.to_3x3().inverted().transposed()
        pc = pieces[oi] if pieces else 0; seen = {}
        for t in me.loop_triangles:
            fn = (nm @ t.normal).normalized()
            if cull and fn.dot(eye) < 0.02: continue
            tri = []
            for vi in t.vertices:
                if vi not in seen:
                    p = M @ me.vertices[vi].co; sx, sy = p.x, p.y * SINP + p.z * COSP; seen[vi] = len(V) // 3
                    V += [round(p.x * gap, 4), round(p.z, 4), round(-p.y * gap, 4)]; U += [round((px + (sx - r[0]) * PX) / A, 5), round((py + ph - (sy - r[1]) * PX) / A, 5)]; P.append(pc)
                tri.append(seen[vi])
            I += [tri[0], tri[2], tri[1]]
    shapes[n] = dict(v=V, uv=U, i=I)
    if pieces: shapes[n]['p'] = P
    print(n, len(I) // 3, 'треуг.')
def clear():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
for n in SPR:
    clear()
    if n.startswith('floor'):
        o = floor_tile(int(n[5]))[:1]; export(n, o)
    elif n.startswith('crate'):
        export(n, [block('b', (CR_W + 0.012, CR_D + 0.012, CR_H + 0.012), (0, 0, CR_H / 2 + 0.006), None, 0.016, seg=1)])
        clear(); keep = [o for o in crate(int(n[5]), f'{CACHE}/fig{n[5]}.png') if o.data.name.split('.')[0] not in ('core', 'rivet')]
        for o in keep: o.modifiers.clear()
        bpy.context.view_layer.update(); export(n, keep, False, [o['piece'] for o in keep]); shapes['broken' + n[5]] = shapes.pop(n)
        clear(); export(n, [block('b', (CR_W + 0.012, CR_D + 0.012, CR_H + 0.012), (0, 0, CR_H / 2 + 0.006), None, 0.016, seg=1)])
    elif n == 'wall':
        T = turn; globals()['turn_n'] = 30; import props
        def low(name, prof, mat=None, k=40, *a, **q): return T(name, prof, mat, min(k, 32), *a, **q)
        props.turn = low; obs = props.insulator(); props.turn = T; bpy.context.view_layer.update(); export(n, obs)
    elif n == 'coil':
        obs = [o for o in coil() if o.data.name.split('.')[0] not in ('lug',)]
        for o in obs:
            if o.data.name.startswith('wire'): bpy.data.objects.remove(o); break
        obs = [o for o in bpy.data.objects if not o.data.name.startswith('lug')] + [turn('w', [(0.232, 0.17), (0.180, 0.53), (0, 0.53)], None, 16)]
        bpy.context.view_layer.update(); export(n, obs)
    else:
        obs = pickup(int(n[4])); bpy.context.view_layer.update(); export(n, obs)
json.dump(dict(atlas=A, shapes=shapes, shadow=SHADOW), open(DST + '/shapes.json', 'w'), separators=(',', ':'))
for f in sorted(glob.glob(DST + '/*')): print(os.path.basename(f), os.path.getsize(f) // 1024, 'КБ')
