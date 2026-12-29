"""Фигура Лихтенберга: след разряда. Рост по модели пробоя диэлектрика -> серая картинка."""
import numpy as np, sys, os
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import binary_dilation, convolve
def grow(n=96, steps=1500, eta=1.7, seed=1, src=None):
    rng = np.random.default_rng(seed); y, x = np.mgrid[:n, :n]; R = np.hypot(x - n / 2, y - n / 2)
    on = np.zeros((n, n), bool); c = src or (n // 2, n // 2); on[c] = True; par = {}; rim = np.maximum(abs(x - n / 2), abs(y - n / 2)) > n * 0.45
    u = np.clip(R / (n * 0.47), 0, 1); K = np.array([[1, 4, 1], [4, 0, 4], [1, 4, 1]]) / 20
    for s in range(steps):
        for _ in range(12 if s else 200): u = convolve(u, K, mode='nearest'); u[on] = 0; u[rim] = 1
        e = binary_dilation(on, np.ones((3, 3))) & ~on; idx = np.argwhere(e); p = np.maximum(u[e], 1e-9) ** eta; p /= p.sum()
        for q in idx[rng.choice(len(idx), 2, p=p)]:
            q = tuple(q)
            if on[q]: continue
            nb = [(q[0] + a, q[1] + b) for a in (-1, 0, 1) for b in (-1, 0, 1) if (a or b) and 0 <= q[0] + a < n and 0 <= q[1] + b < n and on[q[0] + a, q[1] + b]]
            par[q] = nb[rng.integers(len(nb))]; on[q] = True
            if rim[q]: return par
    return par
def draw(par, n=96, size=512, k=1.0):
    kids = {}
    for q, p in par.items(): kids[p] = kids.get(p, 0) + 1
    w = {q: 1 for q in par}                      # толщина ветки = сколько точек за ней
    for q in list(par)[::-1]:
        if par[q] in w: w[par[q]] += w[q]
    S = size * 2; im = Image.new('L', (S, S)); d = ImageDraw.Draw(im); f = S / n; rng = np.random.default_rng(0)
    jit = {}; j = lambda q: jit.setdefault(q, ((q[1] + 0.5 + rng.uniform(-.35, .35)) * f, (q[0] + 0.5 + rng.uniform(-.35, .35)) * f))
    for q, p in sorted(par.items(), key=lambda t: w[t[0]]):
        t = (1.2 + 1.15 * w[q] ** 0.42) * S / 1024 * k; v = int(110 + 145 * min(1, w[q] / 60)); a, b = j(q), j(p); d.line([a, b], fill=v, width=max(1, round(t))); r = t / 2; d.ellipse([a[0] - r, a[1] - r, a[0] + r, a[1] + r], fill=v)
    return im.resize((size, size), Image.LANCZOS)
if __name__ == '__main__':
    out = sys.argv[1]
    for i in range(3): draw(grow(seed=i + 3), k=2.6).save(f'{out}/fig{i}.png')
