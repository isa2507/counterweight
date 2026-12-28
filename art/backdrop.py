"""Рисованный фон за ареной: грозовое небо, слои облаков, далёкие острова с громоотводами -> assets/tex/sky.png"""
import skia, numpy as np, math, os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'tex')
N = 1024
hx = lambda h, a=255: skia.Color(int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)
def paint(c, blur=0):
    p = skia.Paint(AntiAlias=True, Color=c)
    if blur: p.setMaskFilter(skia.MaskFilter.MakeBlur(skia.kNormal_BlurStyle, blur))
    return p
s = skia.Surface(N, N); c = s.getCanvas()
g = skia.Paint(); g.setShader(skia.GradientShader.MakeLinear([(0, 0), (0, N)], [hx('2f63c4'), hx('4f97e2'), hx('8fd0f3'), hx('5fa6e2'), hx('3a6cc0')], [0, .30, .56, .78, 1])); c.drawPaint(g)
def merged(circles, dx=0, dy=0, k=1.0, floor=None):
    b = skia.OpBuilder()
    if floor is not None: p = skia.Path(); p.addRect(skia.Rect.MakeLTRB(-90, floor, N + 90, N + 90)); b.add(p, skia.kUnion_PathOp)
    for x, y, r in circles: p = skia.Path(); p.addCircle(x + dx, y + dy, r * k); b.add(p, skia.kUnion_PathOp)
    return b.resolve()
def bank(y, h, seed, base, lit, edge, n=15, x0=-60, x1=N + 60, blur=0.0):
    """Гряда облаков: тёмное тело, светлые верхушки, тонкая кромка света."""
    r = np.random.RandomState(seed); cs = []
    for i in range(n):
        x = x0 + (x1 - x0) * (i + r.uniform(-.3, .3)) / (n - 1); q = h * r.uniform(.55, 1.1); cs.append((x, y + r.uniform(-.35, .25) * h, q))
        cs.append((x + r.uniform(-.7, .7) * h, y + .5 * h, h * r.uniform(.5, .9)))
    body = merged(cs, floor=y + .2 * h)
    c.drawPath(body, paint(edge, blur)); c.save(); c.clipPath(body, True)
    c.drawPath(merged(cs, 0, h * .09, 1.0, y + .3 * h), paint(lit, blur)); c.drawPath(merged(cs, h * .13, h * .42, .96, y + .62 * h), paint(base, blur)); c.restore()
def isle(x, y, k, seed, top, side, deep):
    """Далёкий остров: шапка зелени, скала клином, мачта с кольцами."""
    r = np.random.RandomState(seed); w = 90 * k
    p = skia.Path(); p.moveTo(x - w, y); pts = [(-.72, .34), (-.46, .52), (-.30, .92), (-.05, 1.25), (.16, .86), (.42, .60), (.70, .30), (1, 0)]
    for a, b in pts: p.lineTo(x + a * w, y + b * w * .9)
    p.close(); c.drawPath(p, paint(side)); q = skia.Path(); q.moveTo(x + .05 * w, y); [q.lineTo(x + a * w, y + b * w * .9) for a, b in pts[3:]]; q.close(); c.drawPath(q, paint(deep))
    m = w * .055; mx = x + w * .28
    c.drawRect(skia.Rect.MakeLTRB(mx - m, y - w * 1.15, mx + m, y), paint(deep))
    for i in range(4): c.drawRoundRect(skia.Rect.MakeXYWH(mx - w * (.20 - .025 * i), y - w * (.38 + .19 * i), w * (.40 - .05 * i), w * .085), 9, 9, paint(side))
    c.drawCircle(mx, y - w * 1.22, w * .30, paint(hx('ffe9a0', 90), 14 * k)); c.drawCircle(mx, y - w * 1.22, w * .13, paint(hx('fff0b0')))
    c.drawOval(skia.Rect.MakeXYWH(x - w * 1.03, y - w * .15, w * 2.06, w * .36), paint(deep)); c.drawOval(skia.Rect.MakeXYWH(x - w * 1.03, y - w * .19, w * 2.06, w * .33), paint(top))
    cs = [(x - w * .50 + r.uniform(-.1, .1) * w + i * w * .17, y - w * r.uniform(.24, .42), w * r.uniform(.17, .25)) for i in range(4)]; c.drawPath(merged(cs), paint(side)); c.save(); c.clipPath(merged(cs), True); c.drawPath(merged(cs, -w * .05, -w * .07), paint(top)); c.restore()
# сияние и лучи за дальними облаками
c.drawCircle(N * .5, N * .52, 420, paint(hx('d8f4ff', 110), 90))
bank(430, 62, 3, hx('86bfec'), hx('b6def6'), hx('cdebfb'), 17)
isle(96, 440, .72, 1, hx('8fc6d8'), hx('7aa6d8'), hx('6a93cc')); isle(936, 408, .80, 2, hx('8fc6d8'), hx('7aa6d8'), hx('6a93cc')); isle(560, 196, .50, 5, hx('86b9e0'), hx('749fd8'), hx('6590ce')); isle(420, 116, .42, 6, hx('7fb0e0'), hx('6c97d4'), hx('5f89ca'))
bank(545, 74, 5, hx('6aa7e2'), hx('9fd0f2'), hx('c4e7fa'), 15)
isle(60, 640, 1.05, 3, hx('7cc3b4'), hx('6e92cc'), hx('5a7cbc')); isle(972, 610, 1.15, 4, hx('7cc3b4'), hx('6e92cc'), hx('5a7cbc'))
bank(735, 84, 8, hx('4f86cf'), hx('7fb6e8'), hx('a9d6f5'), 13)
bank(880, 92, 12, hx('3a68b6'), hx('5d95d8'), hx('86bcec'), 12)
bank(1000, 80, 14, hx('2c549c'), hx('4a7fc6'), hx('70a8e0'), 12)
s.makeImageSnapshot().save(f'{OUT}/sky.png', skia.kPNG)
open(f'{OUT}/sky.png.import', 'w').write('[remap]\n\nimporter="keep"\n')
print('sky', os.path.getsize(f'{OUT}/sky.png') // 1024, 'КБ')
