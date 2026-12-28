"""Герой «Ловец молний»: одно тело, сменные части, скелет и анимации -> assets/models/hero.glb"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
import bpy, numpy as np, math
from clay import *
bpy.ops.wm.read_factory_settings(use_empty=True)
QUICK = '--quick' in sys.argv

# палитра
MAIN, DARK, ACC, WOOD, METAL, RUBBER, SKIN, HAIR, GLOW0, GLOW1, WHITE, PANTS, GLASS, GLOVE = range(14)
M = mirror

# ---------- голова ----------
HC = V(0, 0, 0.87)
f_skull = union(ell((0, 0, 0.885), (0.300, 0.268, 0.262)), ell((0, -0.030, 0.775), (0.262, 0.222, 0.158)),
                M(ell((0.150, -0.130, 0.765), (0.108, 0.092, 0.085))), k=0.09)
f_skull = cut(f_skull, M(ell((0.118, -0.335, 0.865), (0.088, 0.075, 0.105))), 0.06)       # глазницы
f_ear = cut(ell((0.300, 0.020, 0.815), (0.042, 0.062, 0.076)), ell((0.338, 0.000, 0.815), (0.034, 0.038, 0.050)), 0.02)
f_nose = ell((0, -0.262, 0.792), (0.036, 0.040, 0.029))
f_head = union(f_skull, M(f_ear), f_nose, k=0.022)
f_neck = cone((0, 0.01, 0.55), (0, 0.01, 0.70), 0.085, 0.09)

# ---------- тело: общий силуэт для расчёта теней ----------
SH, EL, WR, HA = V(0.150, 0.005, 0.545), V(0.232, 0.0, 0.442), V(0.292, -0.012, 0.348), V(0.318, -0.020, 0.288)
HIP, ANK = V(0.088, 0, 0.30), V(0.100, 0.005, 0.10)
f_legs = M(union(cone(HIP, ANK, 0.088, 0.072), ball((0, 0, 0.31), 0.13), k=0.05))

def fold(amp, n, z0, z1, ph=0.0):
    """Складки ткани, нарастают к подолу."""
    def w(p):
        a = np.arctan2(p[:, 1], p[:, 0]); k = np.clip((z0 - p[:, 2]) / (z0 - z1), 0, 1) ** 1.3
        return amp * k * (np.sin(n * a + ph) + 0.4 * np.sin((n * 2 + 1) * a + 1.3 + ph))
    return w

def ribs(f, amp, freq, axis_a, axis_b):
    a, b = V(*axis_a), V(*axis_b); d = (b - a) / np.linalg.norm(b - a)
    return lambda p: f(p) + amp * np.sin(((p - a) @ d) * freq)

# --- дождевик ---
wf = fold(0.012, 7, 0.46, 0.24)
f_bell = lathe([(0, 0.245), (0.232, 0.232), (0.236, 0.246), (0.212, 0.33), (0.182, 0.42), (0.168, 0.50), (0.150, 0.570), (0.10, 0.612), (0, 0.62)], r=0.012, sq=(1, 0.86))
f_bell2 = lambda p: f_bell(p) * 0.9 - wf(p)
f_sleeve = union(cone(SH, EL, 0.074, 0.072), cone(EL, WR, 0.072, 0.082), k=0.03)
f_sleeve = ribs(f_sleeve, 0.0035, 95, SH, WR)
f_coat = union(f_bell2, M(f_sleeve), k=0.045)
def front_y(z):  # передняя поверхность плаща
    p = np.array([[0, y, z] for y in np.linspace(-0.4, 0, 400)]); d = f_coat(p); return p[np.argmax(d < 0), 1]
f_placket = lambda p: np.maximum(np.maximum(np.abs(p[:, 0]) - 0.036, np.abs(f_coat(p)) - 0.013), np.maximum(p[:, 1] + 0.02, np.maximum(p[:, 2] - 0.60, 0.262 - p[:, 2]))) - 0.004
f_bell3 = union(f_bell2, M(ball(tuple(SH), 0.070)), k=0.04)                              # туловище отдельно от рукавов: шов вместо перепонки
f_sleeves = M(f_sleeve)
f_coat_g = cut(f_bell3, lambda p: np.maximum(np.maximum(np.abs(np.abs(p[:, 0]) - 0.044) - 0.004, np.abs(f_coat(p)) - 0.010), p[:, 1] + 0.02), 0.008)
f_hem = lambda p: np.hypot(f_bell2(p) - 0.003, (p[:, 2] - 0.252) * 0.72) - 0.0175
f_hood = union(torus((0, 0.022, 0.612), 0.128, 0.050, rot(x=14), (1.08, 0.95)), ell((0, 0.150, 0.585), (0.140, 0.075, 0.085)), k=0.06)
f_hood = lambda p, g=f_hood: g(p) + 0.006 * np.sin(np.arctan2(p[:, 1], p[:, 0]) * 9 + p[:, 2] * 30)
f_hoodin = torus((0, 0.012, 0.640), 0.112, 0.024, rot(x=14), (1.08, 0.95))
def on_front(z, x=0.0, up=0.0):
    p = np.array([[x, y, z] for y in np.linspace(-0.4, 0, 500)]); d = f_coat(p); return V(x, p[np.argmax(d < 0), 1] - up, z)
f_toggles = union(*[cone(on_front(z, -0.026, 0.020), on_front(z, 0.026, 0.020), 0.0135, 0.0135) for z in (0.52, 0.435, 0.35)])
f_loops = union(*[path([on_front(z, s * 0.022, 0.016), on_front(z + 0.012, s * 0.060, 0.012), on_front(z - 0.012, s * 0.060, 0.012), on_front(z, s * 0.022, 0.016)], [0.006] * 4) for z in (0.52, 0.435, 0.35) for s in (1, -1)])
pk = on_front(0.365, 0.128)
f_pocket = M(union(box(pk + V(0, 0.004, -0.022), (0.044, 0.024, 0.040), 0.014, rot(z=30, x=6)), box(pk + V(0, -0.004, 0.022), (0.050, 0.026, 0.017), 0.012, rot(z=30, x=6)), k=0.004))
f_cuff = M(cone(WR + (WR - EL) * -0.10, WR + (WR - EL) * 0.10, 0.092, 0.097))
f_cuff = lambda p, g=f_cuff: np.maximum(g(p), -(M(cone(WR, HA, 0.060, 0.062))(p)))

# --- комбинезон и свитер ---
f_torso = lathe([(0, 0.27), (0.150, 0.27), (0.182, 0.33), (0.178, 0.42), (0.165, 0.50), (0.145, 0.57), (0.09, 0.61), (0, 0.62)], r=0.010, sq=(1, 0.86))
kn = lambda f, a: (lambda p: f(p) + a * np.sin(p[:, 0] * 150) * np.sin(p[:, 2] * 105))
f_swsleeves = M(kn(union(cone(SH, EL, 0.076, 0.074), cone(EL, WR, 0.074, 0.080), k=0.03), 0.0022))
f_swbody = union(kn(f_torso, 0.0022), M(ball(tuple(SH), 0.072)), k=0.04)
f_sweat = union(kn(f_torso, 0.0022), M(union(cone(SH, EL, 0.076, 0.074), cone(EL, WR, 0.074, 0.080), k=0.03)), k=0.04)
f_collar = lambda p: torus((0, 0.012, 0.625), 0.112, 0.036, rot(x=8), (1.05, 0.95))(p) + 0.003 * np.sin(np.arctan2(p[:, 1], p[:, 0]) * 26)
f_scuff = lambda p: M(cone(WR - (WR - EL) * 0.10, WR + (WR - EL) * 0.12, 0.084, 0.080))(p) + 0.003 * np.sin(np.arctan2(p[:, 1] + 0.012, np.abs(p[:, 0]) - 0.292) * 14)
f_overbase = union(grow(f_torso, 0.012), M(union(cone(HIP, ANK + V(0, 0, 0.03), 0.112, 0.098), k=0.05)), k=0.06)
bibz = lambda p: 0.515 - np.clip((np.abs(p[:, 0]) - 0.075) * 9, 0, 1) ** 1.0 * 0.115 + np.clip(p[:, 1] * 6, 0, 1) * 0.02
f_overall = lambda p: -smin(-f_overbase(p), -(p[:, 2] - bibz(p)) * 0.8, 0.018)
f_strap = lambda p: np.maximum(np.abs(f_torso(p) - 0.018) - 0.011, np.maximum(np.abs(np.abs(p[:, 0]) - 0.088 + (p[:, 1] > 0) * 0.02) - 0.024, 0.47 - p[:, 2])) - 0.004
def of(z, x=0.0, up=0.0, f=None):
    p = np.array([[x, y, z] for y in np.linspace(-0.4, 0, 500)]); d = (f or f_overbase)(p); return V(x, p[np.argmax(d < 0), 1] - up, z)
f_bibpocket = box(of(0.42) + V(0, 0.002, 0), (0.062, 0.018, 0.046), 0.014, rot(x=-4))
f_bibflap = box(of(0.452) + V(0, -0.004, 0), (0.068, 0.019, 0.014), 0.010, rot(x=-4))
f_obut = union(M(ell(of(0.492, 0.088, 0.010), (0.022, 0.012, 0.022))), ell(of(0.450, 0, 0.024), (0.013, 0.008, 0.013)))
f_obolt = None
f_ocuff = M(cone(ANK + V(0, 0, 0.055), ANK + V(0, 0, 0.085), 0.108, 0.110))

# --- перчатки ---
f_hand = M(union(ell(HA + V(0.006, -0.006, -0.012), (0.060, 0.068, 0.072), rot(y=-28)), cone(HA + V(-0.030, -0.040, 0.012), HA + V(-0.046, -0.078, -0.012), 0.026, 0.024),
                 cone(WR, HA, 0.050, 0.052), k=0.022))
fing = union(*[box(HA + V(0.020 + 0.004 * abs(i), -0.006 + i * 0.030, -0.082), (0.05, 0.0028, 0.034), 0.002, rot(y=-28)) for i in (-0.5, 0.55)])
f_hand = cut(f_hand, M(fing), 0.012)
f_glcuff = M(lathe([(0.058, -0.022), (0.080, 0.028), (0.090, 0.030), (0.090, 0.016), (0.070, -0.026)], WR + (HA - WR) * 0.42, 0.006, rot(y=-28)))

# ---------- обувь ----------
def shoe(x):
    s = 1
    return union(ell((x + 0.004, -0.075, 0.062), (0.074, 0.098, 0.062)), ell((x, 0.040, 0.062), (0.066, 0.070, 0.064)), k=0.05)
f_bootfoot = union(shoe(0.100), cone((0.100, 0.022, 0.07), (0.098, 0.018, 0.215), 0.070, 0.082), k=0.04)
f_boot = M(both(f_bootfoot, half((0, 0, -1), -0.012), 0.01))
f_bootin = M(cone((0.098, 0.018, 0.200), (0.098, 0.018, 0.29), 0.066, 0.070))
f_boot = cut(f_boot, f_bootin, 0.004)
f_bootrim = M(torus((0.098, 0.018, 0.222), 0.079, 0.016))
sole = lambda p: np.maximum(np.abs(p[:, 2] - 0.022) - 0.016, shoe(0.100)(np.c_[p[:, 0], p[:, 1], np.full(len(p), 0.055)]) - 0.010) - 0.006
f_sole = M(sole)
f_boottoe = M(both(grow(shoe(0.100), 0.006), lambda p: np.maximum(p[:, 1] + 0.108, p[:, 2] - 0.085), 0.006))
f_snk = M(both(union(shoe(0.100), cone((0.100, 0.030, 0.07), (0.100, 0.030, 0.135), 0.068, 0.074), k=0.04), half((0, 0, -1), -0.012), 0.01))
f_snktoe = M(both(grow(shoe(0.100), 0.007), lambda p: np.maximum(p[:, 1] + 0.112, p[:, 2] - 0.075), 0.008))
f_laces = M(union(*[cone((0.066, -0.068 + i * 0.030, 0.119 + i * 0.010), (0.140, -0.068 + i * 0.030, 0.119 + i * 0.010), 0.0085, 0.0085) for i in range(3)]))
f_sock = lambda p: M(cone((0.100, 0.022, 0.12), (0.098, 0.014, 0.20), 0.066, 0.068))(p) + 0.003 * np.sin(p[:, 2] * 260)

# ---------- волосы ----------
def capz(p):  # линия роста волос
    return np.interp(p[:, 1], [-0.27, -0.12, 0.02, 0.10, 0.27], [1.030, 0.985, 0.900, 0.760, 0.690])
f_scalp = lambda p: -smin(-(grow(ell((0, 0.012, 0.885), (0.312, 0.284, 0.278)), 0.010)(p)), -((capz(p) - p[:, 2]) * 0.8), 0.03)
H = lambda x, y, z: (x, y, z)
tousle = [strand((0.02, -0.10, 1.15), (0.14, -0.33, 1.14), (0.205, -0.285, 0.965), 0.072), strand((-0.02, -0.10, 1.15), (0.00, -0.36, 1.13), (0.075, -0.315, 0.985), 0.074),
          strand((-0.06, -0.09, 1.14), (-0.13, -0.34, 1.12), (-0.075, -0.310, 0.975), 0.070), strand((-0.10, -0.07, 1.13), (-0.24, -0.29, 1.08), (-0.225, -0.250, 0.930), 0.072),
          strand((0.13, -0.02, 1.13), (0.32, -0.16, 1.05), (0.292, -0.150, 0.850), 0.070), strand((-0.15, -0.01, 1.12), (-0.34, -0.13, 1.03), (-0.300, -0.140, 0.840), 0.068),
          strand((0.18, 0.06, 1.10), (0.37, 0.06, 1.00), (0.335, 0.080, 0.780), 0.075), strand((-0.18, 0.06, 1.10), (-0.37, 0.06, 1.00), (-0.335, 0.080, 0.780), 0.075),
          strand((0.10, 0.14, 1.08), (0.26, 0.30, 0.95), (0.250, 0.270, 0.690), 0.085), strand((-0.10, 0.14, 1.08), (-0.26, 0.30, 0.95), (-0.250, 0.270, 0.690), 0.085),
          strand((0.02, 0.15, 1.10), (0.06, 0.38, 0.95), (0.090, 0.330, 0.660), 0.090), strand((-0.02, 0.15, 1.10), (-0.08, 0.38, 0.95), (-0.110, 0.325, 0.665), 0.088),
          strand((0.02, 0.02, 1.12), (0.02, 0.00, 1.26), (0.130, -0.060, 1.285), 0.070), strand((-0.04, 0.05, 1.12), (-0.08, 0.06, 1.25), (-0.170, 0.000, 1.255), 0.066), strand((0.04, 0.10, 1.10), (0.10, 0.18, 1.22), (0.060, 0.260, 1.225), 0.066)]
f_tousle = union(f_scalp, *tousle, k=0.014)
bob = [strand((0.05, -0.08, 1.15), (0.24, -0.31, 1.12), (0.262, -0.215, 0.905), 0.082), strand((0.03, -0.09, 1.15), (0.10, -0.37, 1.12), (0.175, -0.290, 0.965), 0.074),
       strand((-0.01, -0.09, 1.15), (-0.12, -0.38, 1.13), (-0.205, -0.275, 0.950), 0.080), strand((-0.05, -0.07, 1.14), (-0.28, -0.27, 1.10), (-0.275, -0.195, 0.890), 0.080),
       strand((0.17, 0.02, 1.10), (0.38, -0.05, 0.98), (0.300, -0.130, 0.700), 0.082, tip=0.018), strand((-0.17, 0.02, 1.10), (-0.38, -0.05, 0.98), (-0.300, -0.130, 0.700), 0.082, tip=0.018),
       strand((0.17, 0.10, 1.08), (0.38, 0.16, 0.95), (0.300, 0.110, 0.655), 0.095, tip=0.03), strand((-0.17, 0.10, 1.08), (-0.38, 0.16, 0.95), (-0.300, 0.110, 0.655), 0.095, tip=0.03),
       strand((0.07, 0.14, 1.08), (0.19, 0.38, 0.95), (0.150, 0.270, 0.640), 0.105, tip=0.03), strand((-0.07, 0.14, 1.08), (-0.19, 0.38, 0.95), (-0.150, 0.270, 0.640), 0.105, tip=0.03)]
f_bob = union(f_scalp, *bob, k=0.016)
swirl = lambda p, s: ell((s * 0.215, 0.05, 1.170), (0.108, 0.104, 0.100))(p) + 0.007 * np.sin(np.arctan2(p[:, 1] - 0.05, (p[:, 0] - s * 0.215) * s) * 2 + (p[:, 2] - 1.17) * 55)
f_buns = lambda p: np.minimum(swirl(p, 1), swirl(p, -1))
f_ties = M(torus((0.180, 0.045, 1.098), 0.062, 0.020, rot(y=24)))

# ---------- шапки ----------
TILT = rot(x=-13)
dome = ell((0, 0.018, 0.925), (0.334, 0.312, 0.262))
brim_z = lambda r, b: 0.030 + (r - 0.31) * (0.95 * (1 - b) ** 2 - 1.05 * b ** 1.2)
def sou_brim(q):                                       # поля: спереди короче и вверх, сзади длинные и вниз
    a = np.arctan2(q[:, 0], -q[:, 1]); r = np.hypot(q[:, 0] / 1.04, q[:, 1]); b = (1 - np.cos(a)) / 2
    out = 0.415 + 0.090 * b ** 1.5
    z = brim_z(r, b) + 0.012 * np.sin(a * 5) * np.clip((r - 0.32) * 8, 0, 1)
    d = np.abs(q[:, 2] - z) * 0.80 - 0.0135
    return -smin(-d, -(np.maximum(r - out, 0.285 - r)), 0.012)
brim_c = V(0, 0.018, 0.985)
def under(p):                                          # всё, что ниже шапки и её полей
    q = (p - brim_c) @ TILT; a = np.arctan2(q[:, 0], -q[:, 1]); r = np.hypot(q[:, 0] / 1.04, q[:, 1]); b = (1 - np.cos(a)) / 2
    return (q[:, 2] - np.where(r > 0.29, brim_z(r, b), 0.03) + 0.030) * 0.7
f_brim = lambda p: sou_brim((p - brim_c) @ TILT)
def seams(p):
    a = np.arctan2(p[:, 1] - 0.018, p[:, 0]); return 0.0075 * np.exp(-(np.sin(a * 3) / 0.10) ** 2)
f_crown = lambda p: -smin(-(dome(p) - seams(p)), (p - brim_c) @ TILT[:, 2] + 0.012, 0.012)
f_sou = union(f_crown, f_brim, k=0.03)
f_souband = lambda p: np.maximum(np.abs(dome(p) - 0.004) - 0.013, np.abs((p - brim_c) @ TILT[:, 2] - 0.052) - 0.024) - 0.004
f_rod = union(lathe([(0, 0), (0.050, 0), (0.046, 0.016), (0.022, 0.026), (0.014, 0.05), (0.0125, 0.150), (0, 0.150)], (0, 0.018, 1.180), 0.004), ball((0, 0.018, 1.265), 0.024), k=0.01)
bolt = [(0.018, 0.075), (-0.040, -0.008), (-0.006, -0.004), (-0.022, -0.075), (0.042, 0.014), (0.008, 0.010)]
def f_boltshape(c, s, t, r=0.004, R=None):
    B = np.array(bolt) * s; c = V(*c)
    def f(p):
        q = p - c
        if R is not None: q = q @ R
        x, y = q[:, 0], q[:, 2]; d = np.full(len(p), 1e9); sg = np.ones(len(p)); n = len(B)
        for i in range(n):
            a, b = B[i], B[i - 1]; e = b - a; wx, wy = x - a[0], y - a[1]
            u = np.clip((wx * e[0] + wy * e[1]) / (e @ e), 0, 1); d = np.minimum(d, (wx - e[0] * u) ** 2 + (wy - e[1] * u) ** 2)
            c1, c2, c3 = y >= a[1], y < b[1], e[0] * wy > e[1] * wx; sg[(c1 & c2 & c3) | (~c1 & ~c2 & ~c3)] *= -1
        d2 = sg * np.sqrt(d); w = np.abs(q[:, 1]) - t
        return np.minimum(np.maximum(d2, w), 0) + np.hypot(np.maximum(d2, 0), np.maximum(w, 0)) - r
    return f
f_vane = f_boltshape((0, 0.018, 1.392), 1.15, 0.010, 0.006)

f_bean = lambda p: -smin(-(ell((0, 0.020, 0.930), (0.335, 0.312, 0.272))(p) + 0.006 * np.cos(np.arctan2(p[:, 1] - 0.02, p[:, 0]) * 22) * np.clip((1.20 - p[:, 2]) * 8, 0, 1)), (p - brim_c) @ TILT[:, 2] - 0.01, 0.01)
f_beanfold = lambda p: (np.hypot(np.hypot((p[:, 0]) / 1.05, p[:, 1] - 0.018) - 0.305, ((p - brim_c) @ TILT[:, 2] - 0.022) * 0.52) - 0.040) + 0.005 * np.cos(np.arctan2(p[:, 1] - 0.018, p[:, 0]) * 34)
f_pom = lambda p: ball((0, 0.03, 1.262), 0.088)(p) + 0.010 * noise(p, 11, 3)
f_beantag = box((0.0, -0.345, 1.040), (0.040, 0.012, 0.028), 0.008, rot(x=-14))

f_avi = lambda p: -smin(-(grow(ell((0, 0.018, 0.900), (0.322, 0.296, 0.284)), 0.002)(p) - seams(p) * 0.8), -((np.interp(p[:, 1], [-0.30, -0.10, 0.0, 0.10, 0.3], [1.035, 0.975, 0.930, 0.800, 0.740]) - p[:, 2]) * 0.8), 0.018)
f_flap = M(union(ell((0.322, 0.045, 0.850), (0.036, 0.095, 0.110)), ell((0.312, 0.010, 0.740), (0.026, 0.055, 0.075)), k=0.05))
f_avitrim = lambda p: np.maximum(np.abs(grow(ell((0, 0.018, 0.900), (0.322, 0.296, 0.284)), 0.014)(p)) - 0.016, np.abs((np.interp(p[:, 1], [-0.30, -0.10, 0.0, 0.10, 0.3], [1.035, 0.975, 0.930, 0.800, 0.740]) - p[:, 2] + 0.012) * 0.8) - 0.018) - 0.006
GR = rot(x=-24, z=0)
def gog(x): return V(x, -0.268, 1.078), rot(x=-26 - 90 + 90, z=16 if x > 0 else -16)
gc, gr = V(0.104, -0.232, 1.150), rot(z=17) @ rot(x=48)
f_gogring = M(torus(gc, 0.078, 0.021, gr)); f_goglens = M(ell(gc + gr[:, 2] * 0.0, (0.070, 0.070, 0.030), gr))
f_gogbridge = cone((-0.03, -0.256, 1.156), (0.03, -0.256, 1.156), 0.017, 0.017)
f_gogstrap = lambda p: np.maximum(np.abs(grow(ell((0, 0.018, 0.900), (0.322, 0.296, 0.284)), 0.014)(p)) - 0.012, np.abs((p - V(0, 0, 1.085)) @ rot(x=-22)[:, 2]) - 0.026) - 0.004
f_ear_pin = M(ball((0.352, 0.040, 0.850), 0.030))

# ---------- аксессуары ----------
f_pack = union(box((0, 0.232, 0.430), (0.122, 0.066, 0.130), 0.036), box((0, 0.238, 0.556), (0.128, 0.074, 0.030), 0.022), k=0.012)
f_packcells = [ell((s * 0.056, 0.302, 0.432), (0.036, 0.030, 0.082)) for s in (-1, 1)]
f_packcaps = union(*[lathe([(0, -0.014), (0.036, -0.014), (0.040, 0.014), (0, 0.014)], (s * 0.056, 0.300, z), 0.006) for s in (-1, 1) for z in (0.345, 0.520)])
f_packstrap = lambda p: np.maximum(np.maximum(np.abs(f_coat(p) - 0.012) - 0.010, np.abs(np.abs(p[:, 0]) - 0.112) - 0.019), np.maximum(0.40 - p[:, 2] - (p[:, 1] > 0) * 0.2, p[:, 2] - 0.62)) - 0.004
f_scarf = lambda p: torus((0, 0.010, 0.622), 0.136, 0.050, rot(x=10), (1.06, 0.96))(p) + 0.007 * np.sin(np.arctan2(p[:, 1], p[:, 0]) * 7 + p[:, 2] * 60)
f_knot = ell((0.090, -0.150, 0.590), (0.048, 0.040, 0.044))
f_tail = lambda p: path([(0.095, -0.165, 0.575), (0.120, -0.225, 0.510), (0.135, -0.232, 0.420)], [0.030, 0.040, 0.046])(p * V(1, 1, 1)) + 0.0
f_tail2 = lambda p: np.maximum(f_tail(p), np.abs((p - V(0.12, -0.21, 0.5)) @ rot(z=30, x=10)[:, 1]) - 0.016) - 0.004
f_fringe = None

# ---------- сборка ----------
prebake()
R = 0.016 if QUICK else 0.0095
floor = half((0, 0, 1), 0.0)
def P(f, lo, hi, tris, pal, h=None, sharp=None): return Part(f, lo, hi, tris, pal, h or R)
def SYM(x, y0, y1, z0, z1): return ((-x, y0, z0), (x, y1, z1))
objs, PARTS = {}, {}
def item(name, parts, world, **kw):
    for q in parts: q.shade(world, **kw)
    objs[name] = build(name, parts); PARTS[name] = parts

head = P(union(f_head, f_neck, k=0.02), *SYM(0.36, -0.32, 0.30, 0.56, 1.16), 2400, SKIN)
head.uv2 = np.stack([head.v[:, 0] / 0.60 + 0.5, (head.v[:, 2] - 0.58) / 0.60], 1)
head.mask = np.clip((-head.n[:, 1] - 0.05) * 4, 0, 1)
item('head', [head], union(f_head, f_coat, f_hood), power=0.75)

def dress(f): return union(f, f_head)
A = SYM(0.42, -0.30, 0.30, 0.20, 0.64)
item('coat', [P(f_coat_g, *A, 1100, MAIN), P(f_sleeves, *A, 900, MAIN), P(f_placket, *SYM(0.06, -0.30, 0.0, 0.24, 0.62), 160, MAIN), P(f_hem, *SYM(0.31, -0.29, 0.29, 0.20, 0.31), 640, ACC, 0.008),
              P(f_hood, *SYM(0.24, -0.20, 0.28, 0.46, 0.72), 620, MAIN), P(f_hoodin, *SYM(0.20, -0.18, 0.18, 0.58, 0.72), 260, ACC),
              P(f_toggles, *SYM(0.06, -0.33, -0.1, 0.32, 0.55), 130, WOOD, 0.006), P(f_loops, *SYM(0.09, -0.33, -0.1, 0.32, 0.55), 260, ACC, 0.005), P(f_pocket, *SYM(0.22, -0.28, -0.04, 0.28, 0.42), 320, MAIN),
              P(f_cuff, *SYM(0.42, -0.14, 0.12, 0.28, 0.42), 300, DARK), P(f_legs, *SYM(0.22, -0.16, 0.16, 0.06, 0.42), 260, PANTS),
              P(f_hand, *SYM(0.42, -0.14, 0.08, 0.17, 0.38), 620, GLOVE, 0.008)],
     union(f_coat, f_hood, f_head, f_legs, f_hand, f_pocket, f_cuff, floor))
item('overall', [P(f_swbody, *A, 620, ACC), P(f_swsleeves, *A, 760, ACC), P(f_collar, *SYM(0.18, -0.17, 0.18, 0.57, 0.68), 420, ACC), P(f_scuff, *SYM(0.42, -0.12, 0.10, 0.28, 0.42), 340, ACC),
                 P(f_overall, *SYM(0.26, -0.24, 0.24, 0.06, 0.56), 1100, MAIN), P(f_strap, *SYM(0.16, -0.22, 0.22, 0.44, 0.66), 360, MAIN), P(f_bibpocket, *SYM(0.09, -0.24, -0.10, 0.36, 0.48), 180, MAIN),
                 P(f_bibflap, *SYM(0.09, -0.24, -0.10, 0.42, 0.48), 110, DARK), P(f_obut, *SYM(0.13, -0.25, -0.08, 0.43, 0.53), 160, METAL, 0.006), P(f_ocuff, *SYM(0.23, -0.13, 0.14, 0.12, 0.23), 220, DARK),
                 P(f_hand, *SYM(0.42, -0.14, 0.08, 0.17, 0.38), 620, GLOVE, 0.008)],
     union(f_sweat, f_collar, f_head, f_overall, f_hand, floor))
B = SYM(0.20, -0.20, 0.14, -0.01, 0.26)
item('boots', [P(f_boot, *B, 760, DARK, 0.008), P(f_bootrim, *B, 260, ACC, 0.008), P(f_sole, *B, 260, RUBBER, 0.008), P(f_boottoe, *B, 220, ACC, 0.008)], union(f_boot, f_coat, floor))
item('sneakers', [P(f_snk, *B, 560, WHITE, 0.008), P(f_sole, *B, 260, RUBBER, 0.008), P(f_snktoe, *B, 220, MAIN, 0.008), P(f_laces, *B, 220, ACC, 0.007), P(f_sock, *B, 260, ACC, 0.008)], union(f_snk, f_overall, floor))
HB = SYM(0.44, -0.40, 0.44, 0.58, 1.32)
hw = union(f_head, f_coat)
item('hair_tousle', [P(f_tousle, *HB, 2000, HAIR)], union(hw, f_tousle), power=0.9)
item('hair_tousle_cap', [P(both(f_tousle, under, 0.01), *HB, 1100, HAIR)], union(hw, f_tousle), power=0.9)
avi_cut = lambda p: (p[:, 2] - np.interp(p[:, 1], [-0.34, -0.19, -0.09, 0.10, 0.3], [0.60, 0.600, 0.900, 0.790, 0.730])) * 0.8   # под шлемом
item('hair_tousle_avi', [P(both(f_tousle, avi_cut, 0.01), *HB, 900, HAIR)], union(hw, f_tousle), power=0.9)
item('hair_bob_avi', [P(both(f_bob, avi_cut, 0.01), *HB, 900, HAIR)], union(hw, f_bob), power=0.9)
item('hair_bob', [P(f_bob, *HB, 1500, HAIR), P(f_buns, *SYM(0.36, -0.10, 0.18, 1.04, 1.30), 620, HAIR), P(f_ties, *SYM(0.30, -0.08, 0.16, 1.02, 1.17), 260, ACC)], union(hw, f_bob, f_buns), power=0.9)
item('hair_bob_cap', [P(both(f_bob, under, 0.01), *HB, 1100, HAIR)], union(hw, f_bob), power=0.9)
HT = SYM(0.56, -0.46, 0.58, 0.70, 1.52)
item('hat_storm', [P(f_sou, *HT, 2200, MAIN), P(f_souband, *HT, 560, ACC), P(f_rod, *SYM(0.07, -0.05, 0.09, 1.16, 1.36), 260, METAL, 0.006), P(f_vane, *SYM(0.07, -0.02, 0.06, 1.28, 1.50), 150, GLOW0, 0.005)], union(f_sou, f_head), reach=0.12)
item('hat_beanie', [P(f_bean, *HT, 1000, MAIN), P(f_beanfold, *HT, 1100, ACC), P(f_pom, *SYM(0.13, -0.10, 0.16, 1.14, 1.38), 420, ACC), P(f_beantag, *SYM(0.06, -0.38, -0.30, 1.0, 1.08), 60, WOOD, 0.007)], union(f_bean, f_beanfold, f_pom, f_head), reach=0.12)
item('hat_aviator', [P(f_rod, *SYM(0.07, -0.05, 0.09, 1.16, 1.36), 260, METAL, 0.006), P(f_vane, *SYM(0.07, -0.02, 0.06, 1.28, 1.50), 150, GLOW0, 0.005), P(f_avi, *HT, 1000, MAIN), P(f_avitrim, *HT, 700, ACC), P(f_flap, *HT, 420, MAIN), P(f_gogstrap, *HT, 420, WOOD), P(f_gogring, *SYM(0.22, -0.36, -0.10, 1.02, 1.27), 480, METAL, 0.007),
                     P(f_goglens, *SYM(0.22, -0.36, -0.10, 1.02, 1.27), 200, GLASS, 0.007), P(f_gogbridge, *SYM(0.06, -0.30, -0.21, 1.10, 1.20), 60, METAL, 0.006), P(f_ear_pin, *SYM(0.39, 0, 0.08, 0.81, 0.89), 90, METAL, 0.007)],
     union(f_avi, f_flap, f_gogring, f_head), reach=0.12)
item('acc_pack', [P(f_pack, *SYM(0.16, 0.14, 0.33, 0.28, 0.61), 460, WOOD), P(f_packcells[0], (-0.11, 0.25, 0.33), (0, 0.35, 0.54), 150, GLOW0, 0.008), P(f_packcells[1], (0, 0.25, 0.33), (0.11, 0.35, 0.54), 150, GLOW1, 0.008),
                  P(f_packcaps, *SYM(0.11, 0.24, 0.36, 0.31, 0.56), 260, METAL, 0.007), P(f_packstrap, *SYM(0.17, -0.26, 0.26, 0.36, 0.64), 340, WOOD)], union(f_pack, f_coat, f_head))
item('acc_scarf', [P(f_scarf, *SYM(0.24, -0.22, 0.24, 0.52, 0.72), 620, ACC), P(union(f_knot, f_tail2, k=0.02), (0.02, -0.30, 0.34), (0.20, -0.08, 0.66), 300, ACC, 0.008)], union(f_scarf, f_coat, f_head))

worker_done()
exec(open(os.path.join(os.path.dirname(__file__), 'rig.py')).read())
