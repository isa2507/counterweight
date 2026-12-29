"""Пыль, обломки и тень героя: рендер под тем же светом. fx.py <номер> <всего>; без номера - сборка атласа."""
import sys; sys.path.insert(0, __file__.rsplit('/', 1)[0])
from props import *
OUT = CACHE + '/bake'; os.makedirs(OUT, exist_ok=True)
def puff(i):
    fresh(); studio(1.2); r = random.Random(i + 2); m = Mat('dust'); m.pbr((0.80, 0.80, 0.84, 1), 0.95, sss=0.3)
    for k in range(17):
        a, d = r.uniform(0, 6.28), r.uniform(0, 1) ** .6 * 0.27; q = r.uniform(0.11, 0.20) * (1 - d * .8)
        turn('b', [(max(1e-4, q * math.sin(math.pi * j / 14)), -q * math.cos(math.pi * j / 14)) for j in range(1, 14)], m.m, 20, loc=(math.cos(a) * d, r.uniform(-.1, .1), 0.3 + math.sin(a) * d * .9))
    camera(0, 0.3 * COSP, 1, 1, 128); shoot(f'{OUT}/fx_puff{i}.png', 48)
def chunk(i):
    fresh(); studio(); r = random.Random(i + 5); _, wx = wood('w', axis=0); st = plain('stone', '56618c', 0.7)
    if i < 2: block('c', (0.86, 0.20, 0.10), (0, 0, 0.3), wx, 0.02, (r.uniform(20, 50), r.uniform(-20, 20), r.uniform(-25, 25)), taper=0.7)
    else:
        o = block('c', (0.62, 0.55, 0.46), (0, 0, 0.3), st, 0.06, (r.uniform(10, 50), r.uniform(10, 40), r.uniform(0, 90)), taper=0.72)
    camera(0, 0.3 * COSP, 1, 1, 128); shoot(f'{OUT}/fx_chunk{i}.png', 48)
def hero_shadow(_):
    fresh(); studio()
    ball = lambda x, y, z, a, b, c: turn('b', [(max(1e-4, math.sin(math.pi * j / 20)), -math.cos(math.pi * j / 20)) for j in range(1, 20)], None, 28, loc=(x, y, z))
    for x, y, z, a, b, c in ((-.10, 0, .1, .09, .12, .12), (.10, 0, .1, .09, .12, .12), (0, 0, .42, .25, .22, .28), (-.24, 0, .42, .09, .09, .17), (.24, 0, .42, .09, .09, .17), (0, 0, .92, .33, .30, .30), (0, .03, 1.0, .46, .46, .06)):
        o = ball(x, y, z, a, b, c); o.scale = (a, b, c)
    for o in bpy.data.objects:
        if o.type == 'MESH': o.visible_camera = False
    g = block('ground', (12, 12, 0.1), (0, 0, -0.05), plain('g', '808080')); g.is_shadow_catcher = True
    from bake import SHADOW
    camera(SHADOW[0] + SHADOW[2] / 2, SHADOW[1] + SHADOW[3] / 2, SHADOW[2], SHADOW[3], 96); shoot(f'{OUT}/hero_shadow.png', 128)
def pack():
    from PIL import Image
    N = 128; A = np.zeros((N * 2, N * 4, 4), np.float32); y, x = (np.mgrid[:N, :N] + .5) / N * 2 - 1; r = np.hypot(x, y); a = np.arctan2(y, x)
    L = lambda n: np.asarray(Image.open(f'{OUT}/fx_{n}.png').convert('RGBA'), np.float32) / 255
    def put(i, im): A[(i // 4) * N:(i // 4 + 1) * N, (i % 4) * N:(i % 4 + 1) * N] = im
    W = lambda al: np.dstack([np.ones((N, N, 3)), np.clip(al, 0, 1)])
    put(0, L('puff0')); put(1, L('puff1')); put(2, L('chunk0')); put(3, L('chunk2'))
    put(4, W(np.clip(1 - r, 0, 1) ** 2.2))                                                         # сияние
    put(5, W(np.clip(1 - np.abs(y) * (7 + 14 * np.clip(-x, 0, 1)), 0, 1) ** 1.3 * np.clip(1.0 - np.abs(x - .25) * 1.25, 0, 1)))   # искра-черта
    n = 9; k = np.abs(((a / (2 * np.pi) * n + .5) % 1) - .5) * 2; long = 0.62 + 0.36 * np.cos(np.round(a / (2 * np.pi) * n) * 2.4)
    put(6, W(np.clip((long * (1 - k) ** 1.7 + .16 - r) * 9, 0, 1)))                                # удар: рваная звезда
    q = np.clip(1 - np.abs(r - .84) * 9, 0, 1); put(7, W(q ** 1.4 + 0.22 * np.clip(r, 0, .84) ** 5 * (r < .84)))   # ударная волна
    D = os.path.join(HERE, '..', '..', 'assets', 'fight'); Image.fromarray((A * 255 + .5).astype(np.uint8)).save(D + '/fx.webp', lossless=True)
if __name__ == '__main__':
    J = [(puff, 0), (puff, 1), (chunk, 0), (chunk, 2), (hero_shadow, 0)]
    if len(sys.argv) > 2:
        for f, i in J[int(sys.argv[1])::int(sys.argv[2])]: f(i); print('готово', f.__name__, i, flush=True)
    else: pack()
