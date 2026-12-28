"""Рисованные текстуры: трава и камень (бесшовные, серединный тон = без изменений) и атлас эффектов."""
import skia, numpy as np, math, os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'tex')
rgb = lambda r, g, b, a=255: skia.Color(int(r), int(g), int(b), int(a))
def paint(c, a=255, blur=0, w=0):
    p = skia.Paint(AntiAlias=True, Color=c)
    if blur: p.setMaskFilter(skia.MaskFilter.MakeBlur(skia.kNormal_BlurStyle, blur))
    if w: p.setStyle(skia.Paint.kStroke_Style); p.setStrokeWidth(w); p.setStrokeCap(skia.Paint.kRound_Cap); p.setStrokeJoin(skia.Paint.kRound_Join)
    return p
def tiled(n, f):
    s = skia.Surface(n, n); c = s.getCanvas(); c.clear(rgb(128, 128, 128)); f(lambda path, p, x, y, r: [(c.save(), c.translate(dx * n, dy * n), c.drawPath(path, p), c.restore()) for dx in (-1, 0, 1) for dy in (-1, 0, 1) if -r < x + dx * n < n + r and -r < y + dy * n < n + r]); return s
def save(s, name): s.makeImageSnapshot().save(f'{OUT}/{name}.png', skia.kPNG); print(name, os.path.getsize(f'{OUT}/{name}.png') // 1024, 'КБ')
def blade(x, y, a, l, w):
    p = skia.Path(); dx, dy = math.cos(a), math.sin(a); nx, ny = -dy, dx; b = l * 0.18
    p.moveTo(x - nx * w, y - ny * w); p.quadTo(x + dx * l * .5 - nx * w + nx * b, y + dy * l * .5 - ny * w + ny * b, x + dx * l, y + dy * l); p.quadTo(x + dx * l * .5 + nx * w + nx * b, y + dy * l * .5 + ny * w + ny * b, x + nx * w, y + ny * w); p.close(); return p
def grass(d):
    r = np.random.RandomState(4)
    for i in range(26):   # крупные пятна света и тени
        x, y, q = r.uniform(0, 512), r.uniform(0, 512), r.uniform(40, 90); p = skia.Path(); p.addOval(skia.Rect.MakeXYWH(x - q, y - q * .7, 2 * q, 1.4 * q)); up = i % 2
        d(p, paint(rgb(150, 146, 108, 70) if up else rgb(96, 116, 140, 62), blur=22), x, y, 160)
    for i in range(620):  # мазки-травинки пучками
        cx, cy = r.uniform(0, 512, 2); up = r.rand() < .55; c = rgb(166, 158, 118, r.uniform(70, 150)) if up else rgb(92, 112, 124, r.uniform(60, 130))
        for k in (-1, 0, 1): d(blade(cx + k * 5, cy, -math.pi / 2 + k * .42 + r.uniform(-.15, .15), r.uniform(12, 24), 2.6), paint(c), cx, cy, 60)
def rock(d):
    r = np.random.RandomState(9)
    for i in range(150):  # широкие мазки по слоям
        x, y = r.uniform(0, 512, 2); l, h = r.uniform(40, 130), r.uniform(6, 20); p = skia.Path(); p.addRoundRect(skia.Rect.MakeXYWH(x - l / 2, y - h / 2, l, h), h / 2, h / 2); up = r.rand() < .5
        d(p, paint(rgb(160, 150, 138, 70) if up else rgb(100, 100, 122, 66), blur=2.5), x, y, 200)
    for i in range(26):   # трещины со светлой кромкой
        x, y = r.uniform(0, 512, 2); pts = [(x, y)]
        for k in range(4): x, y = x + r.uniform(-26, 26), y + r.uniform(10, 26); pts.append((x, y))
        for off, c, w in ((2.4, rgb(176, 166, 150, 130), 3), (0, rgb(74, 70, 96, 150), 3.2)):
            p = skia.Path(); p.moveTo(pts[0][0] + off, pts[0][1]); [p.lineTo(q[0] + off, q[1]) for q in pts[1:]]; d(p, paint(c, w=w), pts[0][0], pts[0][1], 160)
save(tiled(512, grass), 'grass'); save(tiled(512, rock), 'rock')

# ---------- атлас эффектов 4x2 по 256 ----------
s = skia.Surface(1024, 512); c = s.getCanvas(); c.clear(skia.ColorTRANSPARENT)
def cell(i, f): c.save(); c.translate((i % 4) * 256 + 128, (i // 4) * 256 + 128); c.clipRect(skia.Rect.MakeLTRB(-126, -126, 126, 126)); f(); c.restore()
def star(n, r1, r2, a0=-math.pi / 2, jit=0, seed=1):
    r = np.random.RandomState(seed); p = skia.Path()
    for i in range(n * 2):
        q = (r1 if i % 2 == 0 else r2) * (1 + r.uniform(-jit, jit)); a = a0 + i * math.pi / n; x, y = q * math.cos(a), q * math.sin(a); p.moveTo(x, y) if i == 0 else p.lineTo(x, y)
    p.close(); return p
def puff():
    bl = [(-44, 18, 52), (42, 20, 54), (0, -34, 62), (-6, 42, 50), (-52, -26, 40), (54, -28, 38)]
    for dx, dy, col in ((0, 6, rgb(196, 204, 236)), (-3, -5, rgb(255, 255, 255))):
        for x, y, r in bl: c.drawCircle(x + dx, y + dy, r - (5 if dy < 0 else 0), paint(col))
def spark(): c.drawPath(star(4, 112, 16), paint(rgb(255, 236, 150, 255), blur=4)); c.drawPath(star(4, 92, 11), paint(rgb(255, 255, 255)))
def st():
    q = star(5, 96, 48); c.drawPath(q, paint(rgb(214, 130, 20), w=26)); c.drawPath(q, paint(rgb(255, 206, 44), w=10)); c.drawPath(q, paint(rgb(255, 206, 44))); c.drawPath(star(5, 52, 25), paint(rgb(255, 240, 160)))
def ring(): c.drawCircle(0, 0, 100, paint(rgb(255, 255, 255, 90), blur=7, w=30)); c.drawCircle(0, 0, 104, paint(rgb(255, 255, 255), w=13))
def leaf():
    p = skia.Path(); p.moveTo(0, -84); p.quadTo(64, -20, 0, 84); p.quadTo(-64, -20, 0, -84); c.drawPath(p, paint(rgb(255, 255, 255))); c.drawLine(0, -60, 0, 70, paint(rgb(190, 190, 200), w=7))
def glow():
    p = skia.Paint(AntiAlias=True); p.setShader(skia.GradientShader.MakeRadial((0, 0), 124, [rgb(255, 255, 255, 255), rgb(255, 255, 255, 110), rgb(255, 255, 255, 26), rgb(255, 255, 255, 0)], [0, .28, .62, 1])); c.drawCircle(0, 0, 124, p)
def chunk():
    p = skia.Path(); [p.moveTo(*q) if i == 0 else p.lineTo(*q) for i, q in enumerate([(-70, -30), (-20, -78), (52, -62), (82, 4), (40, 70), (-40, 66), (-82, 20)])]; p.close(); c.drawPath(p, paint(rgb(170, 160, 190)))
    p = skia.Path(); [p.moveTo(*q) if i == 0 else p.lineTo(*q) for i, q in enumerate([(-70, -30), (-20, -78), (52, -62), (30, -14), (-36, 4)])]; p.close(); c.drawPath(p, paint(rgb(255, 255, 255)))
def hit(): c.drawPath(star(9, 118, 62, jit=.14, seed=3), paint(rgb(255, 176, 40))); c.drawPath(star(9, 92, 48, jit=.14, seed=3), paint(rgb(255, 236, 130))); c.drawPath(star(9, 60, 32, jit=.14, seed=3), paint(rgb(255, 255, 255)))
for i, f in enumerate((puff, spark, st, ring, leaf, glow, chunk, hit)): cell(i, f)
save(s, 'fx')
