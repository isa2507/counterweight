"""Заставка и обложка: Звонарь в гравюре, своя работа. python splash.py папка_снимков -> splash.jpg, thumb.jpg, ios/splash.png
Снимки делает splash_model.py. Штрих бежит по форме вещи: шаг линий держится ровным на экране, толщина идёт от тени."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as G, distance_transform_edt as E, zoom
here = Path(__file__).resolve().parent
T = Path(sys.argv[1]); n, u, l = [np.load(T / (k + '.npy')) for k in 'nul']
INK, BONE, RED = np.array([13, 11, 11.]), np.array([236, 205, 165.]), np.array([229, 32, 18.])
HH, WW = l.shape[:2]; Q = WW / 1860                                  # во сколько раз крупнее листа
rng = np.random.RandomState(7)
def cloud(s, seed=0):
    r = np.random.RandomState(seed); k = max(1, int(s / 4)); a = G(r.rand(HH // k + 3, WW // k + 3), s / k); a = zoom(a, k, order=1)[:HH, :WW]; return (a - a.mean()) / a.std()
on = n[..., 3] > .5; kind = np.where(on, np.round(u[..., 1]), -1).astype(int); num = np.where(on, np.round(u[..., 2]), 0).astype(int)
h = u[..., 0]; light = l[..., 0]
N = n[..., :3] * 2 - 1; face = np.clip(-N[..., 1], 0, 1)
tone = np.clip(light / .82, 0, 1.2); tone = G(tone, .8 * Q)
rim = np.clip((N[..., 0] * .80 + N[..., 2] * .25) - .55, 0, 1) * 1.1      # тонкий свет по правому краю, чтобы фигура не тонула
# шаг линий: какой он сейчас на экране и сколько октав до нужного
gy, gx = np.gradient(h); gr = np.hypot(gx, gy); gr[gr > .6] = 0; w = (gr > 0).astype(np.float32); gr = G(gr, 2.5 * Q) / np.maximum(G(w, 2.5 * Q), 1e-3)
want = 7.4 * Q; per = 1 / np.maximum(gr, 1e-5); o = np.log2(np.maximum(per / want, 1e-4)); lo = np.round(o); wob = cloud(26 * Q, 3) * .16 + cloud(5 * Q, 4) * .05
tri = np.abs(((h * 2.0 ** lo + wob) % 1) - .5) * 2                    # 0 - середина линии
mess = cloud(9 * Q, 5) * .045 + cloud(60 * Q, 6) * .035              # линии кончаются не по линейке
gain = np.choose(np.clip(kind, 0, 5), [1.0, .62, 0., 1., .80, 1.0]); fill = np.where(kind == 1, np.clip(-N[..., 0] * .35 + N[..., 2] * .45 - N[..., 1] * .25, 0, 1) * .62, 0)      # ткань в тени колокола видна складками
t = np.where(kind == 3, 1, fill + tone * gain + mess + rim * np.where(kind == 1, .55, .22))
dark = np.clip((.80 - t) / .60, 0, 1.0)
ink = (tri < dark * 1.18 - .10) | (t < .17); ink &= ~(t > .80) | (kind == 2)
ink |= kind == 2
# волоски внутри света: редкие царапины металла
ink |= (np.abs(((h * 2.0 ** (lo + 1) + wob * 2) % 1) - .5) * 2 < .16) & (cloud(13 * Q, 9) > .9) & (t < .95) & (kind != 3)
# контуры: смена вещи и перелом глубины
ed = np.zeros((HH, WW), bool)
for ax in (0, 1): ed |= num != np.roll(num, 1, ax)
line = E(~ed) < (1.9 + .5 * cloud(30 * Q, 8).clip(-1, 1.5)) * Q
out = ~on & (E(~on) < 3.2 * Q)
ink = np.where(kind == 3, False, (ink | line) & on) | out
yy, xx = np.mgrid[0:HH, 0:WW] / Q
disc = np.hypot(xx - 1311, yy - 380) < 483 + cloud(3 * Q, 12) * .5
worn = (cloud(.9 * Q, 13) + cloud(34 * Q, 14) * .9 > 3.15) & disc   # краска местами не легла
grain = cloud(1.3 * Q, 15); paper = cloud(2.2 * Q, 16)
soft = lambda m: np.clip((G(m.astype(np.float32), .62 * Q) + grain * .045 - .5) * 3.2 / 1 + .5, 0, 1)[..., None]
img = np.empty((HH, WW, 3)); img[:] = INK
d = soft(disc) * (1 - soft(worn) * .9); img = img * (1 - d) + RED * d
body = soft(on | out); img = img * (1 - body) + INK * body
body = soft(on & ~ink); img = img * (1 - body) + BONE * body
img *= (1 + paper * .012)[..., None]; img += (grain * .8)[..., None]
full = Image.fromarray(img.clip(0, 255).astype('u1')).resize((1860, 846), Image.LANCZOS)
def title(w):                          # название из title.svg: снимок делает Chromium
    import subprocess, tempfile, os
    f = Path(tempfile.mkdtemp()); svg = (here / 'title.svg').read_text()
    (f / 'a.html').write_text('<body style="margin:0;background:#000"><style>svg{width:%dpx;height:auto;display:block}</style>%s' % (w, svg[svg.index('<svg'):]))
    subprocess.run([os.environ.get('CHROME', '/opt/pw-browsers/chromium'), '--headless', '--no-sandbox', '--hide-scrollbars', '--screenshot=%s/a.png' % f, '--window-size=%d,%d' % (w, w), 'file://%s/a.html' % f], check=True, capture_output=True)
    return Image.open(f / 'a.png').convert('L')
if __name__ == '__main__':
    to = Path(sys.argv[2]) if len(sys.argv) > 2 else here
    full.save(to / 'splash.jpg', quality=84, optimize=True, progressive=True)
    t_ = full.resize((1385, 630), Image.LANCZOS).crop((150, 0, 1350, 630)); m = title(400); m = m.crop(m.point(lambda v: 255 * (v > 90)).getbbox())
    t_.paste(Image.new('RGB', m.size, (244, 223, 188)), (68, 130), m); t_.save(to / 'thumb.jpg', quality=86, optimize=True)
    print('ok', full.size, m.size)
