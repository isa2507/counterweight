"""Грозовые тучи под островом: вид сверху, свет слева. Повторяется по кругу. -> assets/fight/sky.webp"""
import numpy as np, os
from PIL import Image
N = 768
def noise(seed, f):
    g = np.random.default_rng(seed).uniform(0, 1, (f, f)); t = np.arange(N) * f / N; i = t.astype(int); u = t - i; u = u * u * u * (u * (u * 6 - 15) + 10); j = (i + 1) % f
    a = g[np.ix_(i, i)] * (1 - u)[None] + g[np.ix_(i, j)] * u[None]; b = g[np.ix_(j, i)] * (1 - u)[None] + g[np.ix_(j, j)] * u[None]; return a * (1 - u)[:, None] + b * u[:, None]
def puffs(seed, f, r=0.75):
    """Клубы: на каждой точке ближайшие шары."""
    rg = np.random.default_rng(seed); P = (np.stack(np.meshgrid(np.arange(f), np.arange(f)), -1).reshape(-1, 2) + rg.uniform(0, 1, (f * f, 2))) / f; R = rg.uniform(0.55, 1.0, f * f) * r / f * 1.35
    y, x = np.mgrid[:N, :N] / N; h = np.zeros((N, N))
    for (a, b), q in zip(P, R):
        dx = (x - a + .5) % 1 - .5; dy = (y - b + .5) % 1 - .5; d = (dx * dx + dy * dy) / (q * q); h = np.maximum(h, np.sqrt(np.clip(1 - d, 0, 1)) * q * f)
    return h
base = sum(noise(3 + k, 3 * 2 ** k) * 0.55 ** k for k in range(4)); base = (base - base.min()) / np.ptp(base)
h = 0.9 * puffs(1, 5) + 0.42 * puffs(2, 11) + 0.20 * puffs(3, 23); h = h * (0.35 + 0.9 * base) + base * 1.1
gx = (np.roll(h, -2, 1) - np.roll(h, 2, 1)) * 22; gy = (np.roll(h, -2, 0) - np.roll(h, 2, 0)) * 22; nz = 1 / np.sqrt(1 + gx * gx + gy * gy); nx, ny = -gx * nz, -gy * nz
key = np.clip(nx * -0.62 + ny * -0.35 + nz * 0.55, 0, 1); hh = (h - h.min()) / np.ptp(h)
lo, mid, hi = (np.array([int(c[i:i + 2], 16) / 255 for i in (0, 2, 4)]) for c in ('1b2450', '4a62a0', 'c4d6f2'))
t = np.clip(0.15 + 0.55 * hh, 0, 1)[..., None]; c = lo * (1 - t) + mid * t; k = (key ** 1.4 * (0.25 + 0.75 * hh))[..., None] * 0.95; c = c * (1 - k) + hi * k
from scipy.ndimage import gaussian_filter
c = gaussian_filter(np.clip(c, 0, 1), (6, 6, 0), mode='wrap'); c = np.clip((c - 0.36) * 1.18 + 0.36, 0, 1)   # далеко внизу, не в фокусе
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'fight'); os.makedirs(D, exist_ok=True)
Image.fromarray((c * 255).astype(np.uint8)).save(D + '/sky.webp', quality=88, method=6)
