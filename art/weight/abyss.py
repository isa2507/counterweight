"""Что под ареной: расплав, вода дока и чёрная ледяная вода. Плитки 768 px без шва, свои, из шума.
python art/weight/abyss.py  ->  assets/weight/abyss_{0,1,2}.webp"""
import numpy as np
from PIL import Image, ImageFilter
N = 768
rng = np.random.default_rng(11)

def noise(cells, seed):                                   # гладкий шум, края сходятся
    r = np.random.default_rng(seed); g = r.random((cells, cells))
    t = np.arange(N) * cells / N; i = t.astype(int); f = t - i; f = f * f * (3 - 2 * f); j = (i + 1) % cells
    a = g[np.ix_(i, i)]; b = g[np.ix_(i, j)]; c = g[np.ix_(j, i)]; d = g[np.ix_(j, j)]
    fx, fy = f[None, :], f[:, None]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy

def fbm(cells, seed, n=5):
    out = 0; k = 1.0; s = 0
    for o in range(n): out = out + noise(cells * 2 ** o, seed + o) * k; s += k; k *= .5
    return out / s

def plates(count, seed, warp):                            # корка: расстояние до шва между плитами Вороного
    r = np.random.default_rng(seed); p = r.random((count, 2)) * N
    y, x = np.mgrid[0:N, 0:N].astype(float)
    x = x + (fbm(4, seed + 50) - .5) * warp; y = y + (fbm(4, seed + 90) - .5) * warp
    d1 = np.full((N, N), 1e9); d2 = d1.copy(); who = np.zeros((N, N), int)
    for k, (px, py) in enumerate(p):
        dx = np.abs(x - px) % N; dy = np.abs(y - py) % N
        d = np.hypot(np.minimum(dx, N - dx), np.minimum(dy, N - dy))
        near = d < d1; d2 = np.where(near, d1, np.minimum(d2, d)); who = np.where(near, k, who); d1 = np.minimum(d1, d)
    return d2 - d1, who

def ramp(v, stops):
    v = np.clip(v, 0, 1); xs = [s[0] for s in stops]; cs = np.array([[int(s[1][i:i + 2], 16) for i in (0, 2, 4)] for s in stops], float)
    return np.stack([np.interp(v, xs, cs[:, k]) for k in range(3)], -1)

def save(name, rgb, q=78):
    im = Image.fromarray(np.clip(rgb, 0, 255).astype('uint8')); im.save(f'assets/weight/{name}.webp', quality=q, method=6); print(name, im.size)

# расплав: тёмная корка, свет только в швах, чтобы не спорил с ударами на арене
seam, who = plates(34, 3, 150); fine, _ = plates(120, 8, 90)
tone = np.random.default_rng(5).random(34)[who]
crust = .10 + .10 * fbm(16, 20) + .06 * tone
glow = np.exp(-seam / 13.0) * (.55 + .7 * fbm(5, 33)) + .30 * np.exp(-fine / 5.0) * np.clip(fbm(4, 40) * 2.2 - .9, 0, 1)
pool = np.clip((fbm(3, 61) - .60) * 5.0, 0, 1)                # местами корки нет совсем
v = np.clip(crust + glow * .52 + pool * .16, 0, 1)
save('abyss_0', ramp(v, [(0, '0b0607'), (.18, '1d0f10'), (.30, '35140f'), (.48, '7d2510'), (.70, 'd4571a'), (.88, 'ff9a3c'), (1, 'ffd789')]))
# вода дока: та же, что у бортов, вырезана из атласа (bake.js, рисунок 54), стыкуется сама с собой
a = Image.open('assets/weight/atlas.webp').convert('RGB'); x, y = 54 % 7 * 320 + 8, 54 // 7 * 320 + 8
a.crop((x, y, x + 304, y + 304)).save('assets/weight/abyss_1.webp', quality=90, method=6)
# чёрная вода под льдом: плывут тёмные льдины
seam, who = plates(30, 21, 90); tone = np.random.default_rng(9).random(30)[who]
floe = (tone > .52) * np.clip((seam - 14) / 10, 0, 1)
v = .10 + .20 * fbm(5, 91) + floe * (.07 + .12 * fbm(14, 95)) + floe * np.exp(-np.abs(seam - 24) / 5) * .16
save('abyss_2', ramp(v, [(0, '050a14'), (.25, '0c1a2d'), (.45, '223c56'), (.7, '55799a'), (1, 'c6e2f2')]))
