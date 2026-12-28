"""Атлас лиц 4x2: спокойное, моргание, радость, усилие, головокружение, испуг, грусть, подмигивание."""
import skia, os, math
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'tex')
N = 512; CX, EY, DX = 256, 268, 103
hexc = lambda h, a=255: skia.Color(int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)
def P(c, a=255, w=0, blur=0):
    p = skia.Paint(AntiAlias=True, Color=hexc(c, a))
    if w: p.setStyle(skia.Paint.kStroke_Style); p.setStrokeWidth(w); p.setStrokeCap(skia.Paint.kRound_Cap); p.setStrokeJoin(skia.Paint.kRound_Join)
    if blur: p.setMaskFilter(skia.MaskFilter.MakeBlur(skia.kNormal_BlurStyle, blur))
    return p
def oval(c, x, y, rx, ry, p): c.drawOval(skia.Rect.MakeLTRB(x - rx, y - ry, x + rx, y + ry), p)
def curve(c, a, b, d, p):
    q = skia.Path(); q.moveTo(*a); q.quadTo(*b, *d); c.drawPath(q, p)
def draw(c, e, st):
    ink, iris, iris2, brow = st['ink'], st['iris'], st['iris2'], st['brow']
    rx, ry = st['rx'], st['ry']
    blush = {2: 120, 6: 95, 5: 40}.get(e, 78)
    for s in (-1, 1): oval(c, CX + s * 152, 344, 42, 26, P('ff5a5f', blush, blur=13))
    if st.get('freckles'):
        for s in (-1, 1):
            for dx, dy in ((132, 322), (152, 333), (170, 320)): oval(c, CX + s * dx, dy, 5, 4.5, P('a4532f', 150))
    for s in (-1, 1):
        x = CX + s * DX; y = EY
        kind = e
        if e == 7: kind = 2 if s > 0 else 0
        if kind in (0, 3, 5, 6):
            kx, ky = (rx, ry) if kind != 5 else (rx * 1.12, ry * 1.12)
            if kind == 3: ky = ry * 0.80; y += 6
            q = skia.Path(); q.addOval(skia.Rect.MakeLTRB(x - kx, y - ky, x + kx, y + ky))
            c.save()
            if kind == 3: c.clipRect(skia.Rect.MakeLTRB(0, y - ky * 0.62, N, N), skia.ClipOp.kIntersect, True)
            oval(c, x, y, kx + 7, ky + 7, P(ink)); c.clipPath(q, skia.ClipOp.kIntersect, True)
            c.drawPaint(P('ffffff'))
            k = 0.45 if kind == 5 else 1.0
            ix, iy, irx, iry = x - s * 6, y + (0 if kind == 5 else 5), kx * 0.80 * k, ky * 0.80 * k
            g = skia.GradientShader.MakeLinear([(0, iy - iry), (0, iy + iry)], [hexc(iris2), hexc(iris)])
            oval(c, ix, iy, irx + 2, iry + 2, P(ink)); p = P(iris); p.setShader(g); oval(c, ix, iy, irx - 4, iry - 4, p)
            oval(c, ix, iy - 3 * k, irx * 0.52, iry * 0.58, P(ink))
            oval(c, ix, iy + iry * 0.62, irx * 0.50, iry * 0.20, P('ffffff', 90, blur=3))
            oval(c, x, y - ky - 4, kx * 1.2, ky * 0.42, P('5a4a80', 70, blur=5))       # тень века
            oval(c, ix - irx * 0.34, iy - iry * 0.42, irx * 0.34, iry * 0.28, P('ffffff')); oval(c, ix + irx * 0.38, iy + iry * 0.32, irx * 0.16, iry * 0.13, P('ffffff', 235))
            c.restore()
            top = y - ky
            if kind == 3: curve(c, (x - s * 48, y - ky * 0.42), (x - s * 4, y - ky * 0.72), (x + s * 46, y - ky * 0.80), P(ink, w=13))
            else: curve(c, (x - kx - 3, y - ky * 0.42), (x, top - ky * 0.42), (x + kx + 3, y - ky * 0.42), P(ink, w=11))
            if st.get('lash') and kind != 3:
                for a in (0, 1): curve(c, (x + s * (kx * 0.80 + a * 7), y - ky * 0.72 + a * 17), (x + s * (kx + 12), y - ky * 0.92 + a * 15), (x + s * (kx + 22 + a * 3), y - ky * 1.02 + a * 20), P(ink, w=8))
            if kind == 6: oval(c, x + s * 10, y + ky - 2, 18, 10, P('bfefff', 230)); oval(c, x + s * 14, y + ky - 5, 6, 3.5, P('ffffff'))
        elif kind == 1: curve(c, (x - 40, y + 14), (x, y + 38), (x + 40, y + 14), P(ink, w=12))
        elif kind == 2: curve(c, (x - 40, y + 20), (x, y - 44), (x + 40, y + 20), P(ink, w=14))
        elif kind == 4:
            q = skia.Path()
            for i in range(70):
                a = i / 69 * 4.6 * math.pi; r = 5 + i / 69 * 41; X, Y = x + s * r * math.cos(a), y + r * math.sin(a) * 1.08
                q.moveTo(X, Y) if i == 0 else q.lineTo(X, Y)
            oval(c, x, y, 52, 56, P('ffffff')); c.drawPath(q, P(ink, w=9))
        # брови: внутренний и внешний край
        bi, bo, lift = {0: (0, 4, 0), 1: (0, 4, 3), 2: (-4, 6, -10), 3: (26, -8, 10), 4: (-12, 10, -4), 5: (-6, 2, -30), 6: (-24, 14, -4), 7: ((0, 4, 0) if s < 0 else (-6, 4, -16))}[e]
        by = EY - ry - 34 + lift
        curve(c, (x - s * 36, by + bi), (x + s * 2, by - 14 + (bi + bo) / 2), (x + s * 40, by + bo + 4), P(brow, w=15))
    mx, my = CX, 398
    if e in (0, 1): curve(c, (mx - 27, my - 5), (mx, my + 17), (mx + 27, my - 5), P(ink, w=9))
    elif e in (2, 7):
        w, h = (52, 50) if e == 2 else (38, 34)
        q = skia.Path(); q.moveTo(mx - w, my - 14); q.quadTo(mx, my - 4, mx + w, my - 14); q.quadTo(mx + w - 4, my + h, mx, my + h); q.quadTo(mx - w + 4, my + h, mx - w, my - 14); q.close()
        c.drawPath(q, P('6b1f33')); c.save(); c.clipPath(q, skia.ClipOp.kIntersect, True); oval(c, mx, my + h + 2, w * 0.62, h * 0.52, P('ff7383')); c.drawRect(skia.Rect.MakeLTRB(mx - w, my - 22, mx + w, my + 3), P('ffffff')); c.restore(); c.drawPath(q, P(ink, w=8))
    elif e == 3:
        r = skia.RRect.MakeRectXY(skia.Rect.MakeLTRB(mx - 38, my - 15, mx + 38, my + 16), 13, 13); c.drawRRect(r, P('ffffff'))
        for i in (-1, 0, 1): c.drawLine(mx + i * 19, my - 13, mx + i * 19, my + 14, P(ink, 190, w=4))
        c.drawLine(mx - 36, my, mx + 36, my, P(ink, 190, w=4)); c.drawRRect(r, P(ink, w=8))
    elif e == 4:
        q = skia.Path(); q.moveTo(mx - 40, my + 4)
        for i in range(4): q.quadTo(mx - 30 + i * 20, my + (-20 if i % 2 == 0 else 26), mx - 20 + i * 20, my + 3)
        c.drawPath(q, P(ink, w=9)); oval(c, mx + 26, my + 20, 13, 17, P('ff7383'))
    elif e == 5: oval(c, mx, my + 8, 23, 32, P(ink)); oval(c, mx, my + 10, 16, 24, P('6b1f33')); oval(c, mx, my + 24, 13, 9, P('ff7383'))
    elif e == 6: curve(c, (mx - 27, my + 14), (mx, my - 14), (mx + 27, my + 14), P(ink, w=9))
STY = {'face_a': dict(ink='2a1d3a', iris='4fc3e8', iris2='1d5fa8', brow='5b3524', rx=48, ry=62),
       'face_b': dict(ink='2d1a33', iris='7fd16a', iris2='2c7a4b', brow='7a3b2a', rx=50, ry=60, lash=1, freckles=1),
       'face_c': dict(ink='251b2e', iris='d99146', iris2='7a3d1c', brow='2e2230', rx=46, ry=56)}
for n, st in STY.items():
    sf = skia.Surface(N * 4, N * 2); c = sf.getCanvas(); c.clear(skia.ColorTRANSPARENT)
    for e in range(8):
        c.save(); c.translate((e % 4) * N, (e // 4) * N); c.clipRect(skia.Rect.MakeWH(N, N)); draw(c, e, st); c.restore()
    sf.makeImageSnapshot().save(f'{OUT}/{n}.png', skia.kPNG)
    print(n, os.path.getsize(f'{OUT}/{n}.png') // 1024, 'КБ')
