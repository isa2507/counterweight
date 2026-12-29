# Скелет, веса и анимации. Выполняется из hero.py.
from mathutils import Matrix, Euler, Vector
FPS = 30
BONES = {'root': (None, (0, 0, 0)), 'hips': ('root', (0, 0, 0.31)), 'spine': ('hips', (0, 0, 0.42)), 'head': ('spine', (0, 0.01, 0.645)), 'tip': ('head', (0, 0.018, 1.17)), 'scarf': ('spine', (0.095, -0.165, 0.570))}
for s, n in ((1, 'l'), (-1, 'r')):
    m = lambda q: (q[0] * s, q[1], q[2])
    BONES |= {'arm_' + n: ('spine', m(SH)), 'fore_' + n: ('arm_' + n, m(EL)), 'hand_' + n: ('fore_' + n, m(WR)), 'leg_' + n: ('hips', m(HIP)), 'foot_' + n: ('leg_' + n, m(ANK))}
arm = bpy.data.armatures.new('Rig'); rig = bpy.data.objects.new('Rig', arm); bpy.context.scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT')
for n, (par, h) in BONES.items():
    b = arm.edit_bones.new(n); b.head = h; b.tail = (h[0], h[1], h[2] + 0.1); b.roll = 0
    if par: b.parent = arm.edit_bones[par]
bpy.ops.object.mode_set(mode='OBJECT')

def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def body_w(v, legk, sleeve):
    s = np.where(v[:, 0] >= 0, 1, -1); q = v.copy(); q[:, 0] = np.abs(q[:, 0])
    D = {'hips': cone((0, 0, 0.28), (0, 0, 0.37), 0.17, 0.16)(q), 'spine': cone((0, 0, 0.46), (0, 0, 0.60), 0.155, 0.12)(q),
         'arm': cone(SH + V(0.02, 0, -0.01), EL, 0.066, 0.070)(q) + 0.012, 'fore': cone(EL, WR, 0.070, 0.080)(q) + 0.004, 'leg': cone(HIP - V(0, 0, 0.06), ANK, 0.085, 0.10)(q) + 0.01}
    W = {k: np.exp(-np.maximum(d, -0.03) / 0.020) for k, d in D.items()}
    W['leg'] *= legk
    if sleeve: W['hips'] *= 0; W['leg'] *= 0; W['arm'] *= 1.6
    else: W['arm'] *= 0; W['fore'] *= 0
    W['spine'] = np.maximum(W['spine'], 1e-9)
    out = {'hips': W['hips'], 'spine': W['spine']}
    for k in ('arm', 'fore', 'leg'):
        out[k + '_l'] = np.where(s > 0, W[k], 0); out[k + '_r'] = np.where(s < 0, W[k], 0)
    return out
def side(v, n): return {n + '_l': (v[:, 0] >= 0) * 1.0, n + '_r': (v[:, 0] < 0) * 1.0}
MODE = {id(f_hand): 'hand', id(f_glcuff): 'cuff', id(f_cuff): 'cuff', id(f_scuff): 'cuff', id(f_legs): 'legs', id(f_hood): 'spine', id(f_hoodin): 'spine', id(f_collar): 'spine', id(f_toggles): 'mid', id(f_loops): 'mid', id(f_bibpocket): 'mid', id(f_bibflap): 'mid', id(f_obut): 'spine', id(f_ocuff): 'legs'}
def weights(name, part):
    v = part.v; one = np.ones(len(v)); m = MODE.get(id(part.f))
    if name in ('head',) or name.startswith(('hair', 'hat')):
        k = {'hat_storm': smooth(1.17, 1.34, v[:, 2]), 'hat_aviator': smooth(1.18, 1.34, v[:, 2]), 'hat_beanie': smooth(1.15, 1.25, v[:, 2]), 'hair_tousle': smooth(1.13, 1.28, v[:, 2]) * 0.8}.get(name, one * 0)
        return {'head': 1 - k, 'tip': k}
    if name == 'acc_pack': return {'spine': one}
    if name == 'acc_scarf':
        k = smooth(0.575, 0.50, v[:, 2]) * (v[:, 1] < -0.14); return {'spine': 1 - k, 'scarf': k}
    if name in ('boots', 'sneakers'): return side(v, 'foot')
    if m == 'hand': return side(v, 'hand')
    if m == 'cuff': return side(v, 'fore')
    if m == 'legs': return side(v, 'leg')
    if m == 'spine': return {'spine': one}
    if m == 'mid': k = smooth(0.34, 0.46, v[:, 2]); return {'spine': k, 'hips': 1 - k}
    if part.f is f_hem: return {'hips': one * 0.86, 'leg_l': 0.14 * (v[:, 0] > 0), 'leg_r': 0.14 * (v[:, 0] <= 0)}
    return body_w(v, 0.22 if name == 'coat' else 1.0, part.f in (f_sleeves, f_swsleeves))
for name, ob in objs.items():
    W = {b: np.zeros(len(ob.data.vertices)) for b in BONES}; o = 0
    for q in PARTS[name]:
        for b, w in weights(name, q).items(): W[b][o:o + len(q.v)] = w
        o += len(q.v)
    A_ = np.stack(list(W.values()), 1); keep = np.argsort(-A_, 1)[:, :4]; Z_ = np.zeros_like(A_); np.put_along_axis(Z_, keep, np.take_along_axis(A_, keep, 1), 1); Z_ /= Z_.sum(1)[:, None]
    for j, b in enumerate(W):
        idx = np.nonzero(Z_[:, j] > 0.01)[0]
        if len(idx):
            g = ob.vertex_groups.new(name=b)
            for i in idx: g.add([int(i)], float(Z_[i, j]), 'REPLACE')
    ob.parent = rig; mo = ob.modifiers.new('a', 'ARMATURE'); mo.object = rig

# ---------- анимации: углы в градусах, оси мира. +x наклон вперёд, z поворот ----------
S = lambda t: math.sin(2 * math.pi * t); C = lambda t: math.cos(2 * math.pi * t)
def ease(t): t = min(1, max(0, t)); return t * t * (3 - 2 * t)
def bump(t, a, b):  # 0 -> 1 за a, обратно к b
    return ease(t / a) if t < a else 1 - ease((t - a) / (b - a))
def limbs(P, s, fwd=0, out=0, bend=0, twist=0, hand=0, lift=0):
    n = 'l' if s > 0 else 'r'
    P['arm_' + n] = dict(r=(-fwd, -s * out, s * twist)); P['fore_' + n] = dict(r=(-bend, -s * lift, s * bend * 0.25)); P['hand_' + n] = dict(r=(-hand, 0, 0))
def leg(P, s, fwd=0, out=0, up=0, foot=0):
    n = 'l' if s > 0 else 'r'
    P['leg_' + n] = dict(r=(-fwd, -s * out, 0), t=(0, 0, up)); P['foot_' + n] = dict(r=(foot, 0, 0))

def idle(t):
    P = {}; b = S(t)
    P['hips'] = dict(t=(0.006 * S(t), 0, -0.006 + 0.007 * b), r=(0, 1.5 * S(t), 0)); P['spine'] = dict(r=(2 + 1.5 * b, -1.5 * S(t), 0), s=(1 + 0.014 * b, 1 + 0.018 * b, 1 + 0.008 * b))
    P['head'] = dict(r=(-3 + 2.2 * S(t - 0.12), 2.5 * S(t + 0.2), 5 * S(t + 0.1))); P['tip'] = dict(r=(5 * S(t - 0.2), 6 * S(t + 0.05), 0)); P['scarf'] = dict(r=(6 * S(t - 0.2), 0, 0))
    for s in (1, -1): limbs(P, s, 3 + 3 * S(t - 0.15), -10 + 3 * b, 20 + 4 * S(t - 0.2)); leg(P, s, 0, 2)
    return P
def run(t):
    P = {}; a = S(t); u = abs(C(t))
    P['hips'] = dict(t=(0, 0, -0.012 + 0.055 * abs(S(t + 0.12))), r=(4, 5 * a, 13 * a)); P['spine'] = dict(r=(15 + 3 * S(2 * t), -4 * a, -24 * a))
    P['head'] = dict(r=(-12 - 3 * S(2 * t - 0.1), -3 * a, 12 * a)); P['tip'] = dict(r=(-22 + 14 * S(2 * t - 0.15), 0, 0)); P['scarf'] = dict(r=(-10 + 16 * S(2 * t - 0.2), 0, 14 * a))
    for s in (1, -1):
        k = S(t) * s; sw = max(0, C(t) * s)
        leg(P, s, 52 * k + 4, 1, 0.050 * sw, 26 * max(0, -k) - 16 * max(0, k) + 18 * sw); limbs(P, s, -58 * k + 4, 13, 72 + 14 * -k, 0)
    return P
def place(t):
    P = {}; k = bump(t, 0.32, 1.0); o = max(0, S(t * 0.9)) * (t > 0.55) * 0.15
    P['hips'] = dict(t=(0, 0.03 * k, -0.095 * k + 0.03 * o), r=(12 * k, 0, 0)); P['spine'] = dict(r=(34 * k, 0, 0)); P['head'] = dict(r=(-26 * k, 0, 0)); P['tip'] = dict(r=(-24 * k + 30 * bump(t, 0.6, 1.0) * (t > 0.3), 0, 0))
    for s in (1, -1): limbs(P, s, 58 * k, 4 - 10 * k, 20 + 14 * k); leg(P, s, 34 * k, 14 * k, 0.040 * k, -10 * k)
    return P
def fly(t):
    P = {}
    P['hips'] = dict(t=(0, 0, 0.10), r=(-38 + 4 * S(t), 5 * S(t), 0)); P['spine'] = dict(r=(8, 0, 8 * S(t))); P['head'] = dict(r=(22 + 4 * S(2 * t), 6 * S(t), 0)); P['tip'] = dict(r=(34 + 10 * S(2 * t), 0, 0)); P['scarf'] = dict(r=(50, 0, 0))
    for s in (1, -1): limbs(P, s, 74 + 16 * S(t + 0.25 * s), 46 + 14 * S(t + 0.2), 18 + 14 * S(t)); leg(P, s, 66 + 22 * S(t) * s, 12, 0, -20)
    return P
def land(t):
    P = {}; k = (1 - ease(t / 0.8)); w = S(t * 0.9) * (1 - t) * 0.35; q = max(k, 0) - w
    P['hips'] = dict(t=(0, 0, -0.085 * q), r=(-6 * k, 0, 0), s=(1 + 0.16 * q, 1 + 0.16 * q, 1 - 0.18 * q)); P['spine'] = dict(r=(12 * q, 0, 0)); P['head'] = dict(r=(10 * q, 0, 0)); P['tip'] = dict(r=(-26 * q, 0, 0))
    for s in (1, -1): limbs(P, s, 20 * k, 6 + 52 * k, 20); leg(P, s, 24 * k, 18 * k, 0.05 * max(0, q), 0)
    return P
def slam(t):
    P = {}; k = 1 - ease(t / 0.55); w = S(t * 1.1) * (1 - t) * 0.4; q = k - w
    P['hips'] = dict(t=(0, 0.06 * k, 0.05 * k), r=(-10 * k + 12 * w, 0, 0), s=(1 + 0.26 * q, 1 - 0.36 * q, 1 + 0.10 * q)); P['spine'] = dict(r=(-8 * k, 0, 0)); P['head'] = dict(r=(-22 * k + 34 * w, 0, 0), s=(1 + 0.06 * q, 1 - 0.10 * q, 1)); P['tip'] = dict(r=(46 * w, 0, 0))
    for s in (1, -1): limbs(P, s, 6 * k, 6 + 84 * k, 12); leg(P, s, 4, 6 + 26 * k, 0, 0)
    return P
def stun(t):
    P = {}
    P['hips'] = dict(t=(0.022 * S(t), 0.014 * C(t), -0.022), r=(4 * C(t), 7 * S(t), 0)); P['spine'] = dict(r=(9 + 6 * C(t - 0.08), 9 * S(t - 0.08), 0)); P['head'] = dict(r=(8 + 11 * C(t - 0.18), 17 * S(t - 0.18), 6 * S(t))); P['tip'] = dict(r=(18 * C(t - 0.3), 24 * S(t - 0.3), 0)); P['scarf'] = dict(r=(8 * C(t), 0, 0))
    for s in (1, -1): limbs(P, s, 16 + 9 * C(t - 0.2), 12 + 8 * S(t - 0.2) * s, 12); leg(P, s, 5 * C(t) , 9 - 5 * S(t) * s, 0, 0)
    return P
def fall(t):
    P = {}
    P['hips'] = dict(r=(-10, 7 * S(t), 0)); P['spine'] = dict(r=(-8, 0, 9 * S(t))); P['head'] = dict(r=(-20, 8 * S(t), 0)); P['tip'] = dict(r=(0, 14 * S(2 * t), 0)); P['scarf'] = dict(r=(110, 0, 0))
    for s in (1, -1): limbs(P, s, 24 * S(t + 0.25 * s), 132 + 20 * S(2 * t), 14 + 14 * S(2 * t + 0.3)); leg(P, s, 42 * S(t) * s, 12, 0, 20)
    return P
def win(t):
    P = {}; j = (t * 2) % 1; air = max(0, math.sin(math.pi * min(1, max(0, (j - 0.22) / 0.60)))); sq = bump(j, 0.12, 0.26) if j < 0.26 else (bump(j - 0.80, 0.07, 0.20) if j > 0.80 else 0); h = 1 if t < 0.5 else -1
    P['hips'] = dict(t=(0, 0, 0.26 * air - 0.075 * sq), r=(6 * sq - 8 * air, 7 * h * air, 14 * h * air), s=(1 + 0.08 * sq - 0.04 * air, 1 + 0.08 * sq - 0.04 * air, 1 - 0.10 * sq + 0.06 * air)); P['spine'] = dict(r=(14 * sq - 8 * air, 0, 8 * h * air)); P['head'] = dict(r=(6 * sq - 14 * air, -8 * h * air, 0)); P['tip'] = dict(r=(20 * sq - 20 * air, 0, 0)); P['scarf'] = dict(r=(40 * air, 0, 0))
    for s in (1, -1):
        up = 1 if s == h else 0.25; limbs(P, s, 20 * sq + 30 * air, 10 + 112 * air * up, 30 + 10 * sq, lift=34 * air * up); leg(P, s, 26 * sq + 34 * air * (1 if s == h else -0.7), 8 * sq + 6 * air, 0.05 * sq, 24 * air)
    return P
def lose(t):
    P = {}; b = S(2 * t)
    P['hips'] = dict(t=(0, 0.02, -0.035 + 0.005 * b), r=(6, 0, 0)); P['spine'] = dict(r=(24 + 2.5 * b, 0, 0)); P['head'] = dict(r=(20 + 2 * S(2 * t - 0.1), 0, 9 * S(t))); P['tip'] = dict(r=(26 + 5 * S(2 * t - 0.2), 0, 0)); P['scarf'] = dict(r=(-18, 0, 0))
    for s in (1, -1): limbs(P, s, 26 + 3 * b, -2, 6); leg(P, s, 12, 3, 0.012, -4)
    return P
def wave(t):
    P = idle(t); k = min(1, ease(t / 0.15), ease((1 - t) / 0.15))
    P['spine'] = dict(r=(0, 6 * k, 0)); P['head'] = dict(r=(-4 * k, -10 * k, 0))
    limbs(P, -1, 8 + 26 * k, 6 + 84 * k, 20 - 10 * k, lift=(58 + 30 * S(3 * t)) * k); return P
CLIPS = {'idle': (idle, 2.4), 'run': (run, 0.44), 'place': (place, 0.36), 'fly': (fly, 0.4), 'land': (land, 0.34), 'slam': (slam, 0.5), 'stun': (stun, 1.2), 'fall': (fall, 0.6), 'win': (win, 1.5), 'lose': (lose, 2.6), 'wave': (wave, 1.7)}
bpy.context.scene.render.fps = FPS
HEAD = float(os.environ.get('HERO_HEAD', 1.44))   # крупная голова: выражение читается с игровой камеры
LOOKUP = {'idle': 2, 'run': 4, 'win': 2}   # голова приподнята к камере
for b in rig.pose.bones: b.rotation_mode = 'QUATERNION'
rig.animation_data_create()
for cn, (fn, T) in CLIPS.items():
    act = bpy.data.actions.new(cn); rig.animation_data.action = act; N = max(2, round(T * FPS)); prev = {}
    for i in range(N + 1):
        pose = fn(i / N)
        if cn in LOOKUP: h = pose.setdefault('head', {}); r = h.get('r', (0, 0, 0)); h['r'] = (r[0] - LOOKUP[cn], r[1], r[2])
        for b in rig.pose.bones:
            d = pose.get(b.name, {}); Mr = b.bone.matrix_local.to_3x3(); Mi = Mr.inverted()
            q = (Mi @ Euler([math.radians(a) for a in d.get('r', (0, 0, 0))], 'XYZ').to_matrix() @ Mr).to_quaternion()
            if b.name in prev and prev[b.name].dot(q) < 0: q.negate()
            prev[b.name] = q.copy(); b.rotation_quaternion = q; b.location = Mi @ Vector(d.get('t', (0, 0, 0))); sx, sy, sz = d.get('s', (1, 1, 1)); sx, sy, sz = [q * (HEAD if b.name == 'head' else 1) for q in (sx, sy, sz)]; b.scale = (sx, sz, sy)
            b.keyframe_insert('rotation_quaternion', frame=i)
            if b.name in ('hips', 'leg_l', 'leg_r'): b.keyframe_insert('location', frame=i)
            if b.name in ('hips', 'spine', 'head'): b.keyframe_insert('scale', frame=i)
    rig.animation_data.action = None
    tr = rig.animation_data.nla_tracks.new(); tr.name = cn; st = tr.strips.new(cn, 0, act); st.name = cn; tr.mute = True
for b in rig.pose.bones: b.rotation_quaternion = (1, 0, 0, 0); b.location = (0, 0, 0); b.scale = (1, 1, 1)
OUT = os.environ.get('HERO_OUT') or os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'models'); os.makedirs(OUT, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT + '/hero.glb', export_animation_mode='NLA_TRACKS', export_force_sampling=False, export_optimize_animation_size=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_materials='NONE', export_yup=True, export_def_bones=False)
print('размер', os.path.getsize(OUT + '/hero.glb') // 1024, 'КБ')
