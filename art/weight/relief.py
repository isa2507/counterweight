"""Рельеф для живого света на компьютере: карты нормалей из нашего же атласа и полов.
python art/weight/relief.py -> assets/weight/rich/{atlas_n,floor_n0..4}.webp
Выпуклость берётся из силуэта (шлем - купол, ящик - плита с фаской), мелочь - из светлого и тёмного в рисунке."""
import numpy as np, sys, os
from PIL import Image, ImageFilter
from scipy import ndimage as nd
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/weight/'); O = R + 'rich/'
NAMES = "SHADOW BODY FIST HORN GRILL BELL WEDGE SLIT ARMOR GAP CORE CRACKS RIM GLOW SPARK RING SMOKE SHARD SCAR SPEED HEAT PLATE SOCKET WALL FLAME CHEVRON SOLID UNDER PILLAR CRATE_A CRATE_B IRON BOILER BOILING LINKS SHIELD GRATE CHIP JET DOME PUMP SLOTS VALVE SPIKE GEAR ANVIL ANCHOR RIBS THORN STONE FACET LOCKED CHEST MOOR WATER BODY_2 BODY_1 SHOULDER CRATER ICE SNOW CRYSTAL BURST DISC HOOP BAND GAUGE DIAL SPLAT SPLAT_2 TOOL_RAM TOOL_BLAST TOOL_BOUNCE SPLASH GHOST RIFT ARROW".split()
DOME = {"HORN": 34, "GRILL": 40, "BELL": 40, "WEDGE": 26, "VALVE": 20, "SPIKE": 26, "GEAR": 30, "ANVIL": 26, "ANCHOR": 40, "CORE": 60, "RIBS": 60, "THORN": 46, "STONE": 60, "FACET": 34, "FIST": 16, "BODY": 42, "BODY_2": 42, "BODY_1": 42, "SHOULDER": 34, "BOILER": 90, "MOOR": 26, "SHARD": 8, "CHIP": 8, "ARMOR": 8}      # радиус скругления, точек атласа
SLAB = {"PILLAR": 18, "CRATE_A": 9, "CRATE_B": 9, "IRON": 12, "GRATE": 10, "PUMP": 14, "LOCKED": 14, "CHEST": 12, "CRYSTAL": 14, "ICE": 5, "WALL": 0, "SNOW": 10}
def normals(h, k):                     # h в точках, k - сила
    gx = nd.sobel(h, 1) / 8; gy = nd.sobel(h, 0) / 8
    n = np.dstack([-gx * k, gy * k, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True)      # зелёный смотрит вверх, как ждёт Godot
    return n
def detail(rgb, fine, wide):           # светлое выше, тёмное ниже; два масштаба
    l = rgb @ np.array([.30, .59, .11]); return fine * nd.gaussian_filter(l, 1.0) + wide * nd.gaussian_filter(l, 4.0)
def pack(n, half=True):
    im = Image.fromarray(np.clip(n * 127.5 + 127.5, 0, 255).astype('u1'), 'RGB')
    return im.resize((im.width // 2, im.height // 2), Image.BOX) if half else im
os.makedirs(O, exist_ok=True)
what = sys.argv[1:] or ['atlas', 'floor']
if 'atlas' in what:
    a = np.asarray(Image.open(R + 'atlas.webp').convert('RGBA')).astype(float) / 255; H, W = a.shape[:2]; out = np.zeros((H, W, 3)); out[..., 2] = 1
    for i, name in enumerate(NAMES):
        r = DOME.get(name, SLAB.get(name)); y, x = i // 7 * 320, i % 7 * 320
        if r is None: continue
        c = a[y:y + 320, x:x + 320]; m = c[..., 3] > .5; h = np.zeros((320, 320))
        if r > 0:
            d = np.minimum(nd.distance_transform_edt(m), r) / r
            h = (np.sqrt(1 - (1 - d) ** 2) if name in DOME else 1 - (1 - d) ** 2) * r * (.75 if name in DOME else .8)
        h = nd.gaussian_filter(h, 1.6) + detail(c[..., :3] * c[..., 3:], 3.0, 5.0)
        n = normals(h, 1.5); n[~nd.binary_dilation(m, iterations=2)] = (0, 0, 1); out[y:y + 320, x:x + 320] = n
    pack(out).save(O + 'atlas_n.webp', lossless=True, method=6)
if 'floor' in what:
    for i, f in enumerate(['floor', 'floor2', 'floor3', 'floor4', 'floor5']):
        c = np.asarray(Image.open(R + f + '.webp').convert('RGB')).astype(float) / 255
        l = c @ np.array([.30, .59, .11]); l = (l - nd.gaussian_filter(l, 40)) / max(.02, l.std() * 4)      # полы разной яркости, рельеф у всех одной силы
        h = 2.2 * nd.gaussian_filter(l, .8) + 5.0 * nd.gaussian_filter(l, 3.0)
        pack(normals(h, 1.1)).save(O + 'floor_n%d.webp' % i, quality=92, method=6)
for f in sorted(os.listdir(O)): print(f, os.path.getsize(O + f) // 1024, 'КБ')
