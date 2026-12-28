"""Рисованные текстуры: дерево, плиты пола (серединный тон = без изменений) и атлас эффектов."""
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
def wood(d):
    r = np.random.RandomState(3)
    for i in range(230):  # длинные волокна
        x, y = r.uniform(0, 512, 2); l = r.uniform(80, 260); p = skia.Path(); w = r.uniform(-7, 7); p.moveTo(x, y); p.cubicTo(x + l * .3, y + w, x + l * .6, y - w, x + l, y); up = r.rand() < .5
        d(p, paint(rgb(162, 152, 130, 95) if up else rgb(92, 88, 104, 85), w=r.uniform(1.5, 6)), x, y, 300)
    for i in range(7):    # сучки
        x, y = r.uniform(0, 512, 2)
        for q, a in ((20, 60), (13, 80), (6, 130)): p = skia.Path(); p.addOval(skia.Rect.MakeXYWH(x - q * 1.5, y - q * .7, q * 3, q * 1.4)); d(p, paint(rgb(84, 76, 96, a), w=4), x, y, 60)
save(tiled(512, wood), 'wood')

# ---------- пол: четыре плиты 2x2, серединный тон = без изменений ----------
def floor():
    n = 256; s = skia.Surface(2 * n, 2 * n); c = s.getCanvas(); c.clear(rgb(128, 128, 128)); r = np.random.RandomState(21)
    line = lambda pts, col, w: (lambda p: (p.moveTo(*pts[0]), [p.lineTo(*q) for q in pts[1:]], c.drawPath(p, paint(col, w=w))))(skia.Path())
    for i in range(4):
        c.save(); c.translate(i % 2 * n, i // 2 * n); c.clipRect(skia.Rect.MakeWH(n, n))
        for k in range(9):    # тихие пятна
            x, y, q = r.uniform(20, 236), r.uniform(20, 236), r.uniform(18, 46); up = k % 2; c.drawRoundRect(skia.Rect.MakeXYWH(x - q, y - q * .4, 2 * q, .8 * q), q * .4, q * .4, paint(rgb(140, 140, 142, 120) if up else rgb(117, 116, 124, 120), blur=3))
        for k in range(7): x, y = r.uniform(24, 232, 2); c.drawCircle(x, y, r.uniform(2, 4.5), paint(rgb(104, 102, 114, 170)))
        if i in (1, 2):       # трещина от края
            a = [(0, 70), (40, 88), (62, 74), (96, 104), (120, 98)] if i == 1 else [(256, 190), (214, 178), (196, 200), (160, 186)]
            line([(x, y + 4) for x, y in a], rgb(152, 152, 160), 4); line(a, rgb(78, 74, 94), 5); line([a[2], (a[2][0] + (14 if i == 1 else -10), a[2][1] - 26)], rgb(78, 74, 94), 4)
        if i == 3:            # знак тока
            for dy, col in ((4, rgb(150, 150, 158)), (0, rgb(98, 95, 114))):
                c.drawCircle(128, 128 + dy, 74, paint(col, w=11)); p = skia.Path(); [p.moveTo(128 + x * 230, 128 + dy - y * 230) if k == 0 else p.lineTo(128 + x * 230, 128 + dy - y * 230) for k, (x, y) in enumerate([(0.05, 0.19), (-0.115, -0.035), (-0.015, -0.035), (-0.05, -0.19), (0.115, 0.045), (0.012, 0.045)])]; p.close(); c.drawPath(p, paint(col))
        c.restore()
    return s
save(floor(), 'floor')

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
