"""Значок: Звонарь с заставки крупно, квадрат. /opt/bl/v/bin/python icon_model.py папка [доля размера]
Инструменты и съёмка берутся из splash_model.py, здесь только своя постановка."""
from pathlib import Path
src = (Path(__file__).resolve().parent / 'splash_model.py').read_text(encoding='utf-8')
def swap(a, b):
    global src
    assert src.count(a) == 1, a
    src = src.replace(a, b)
swap('W, H, PX = 1860, 846, 200.0', 'W, H, PX = 1000, 1000, 200.0')
swap('S = 1.50\n', 'S = 2.30\n')
swap('M.Translation(at(1318, 574, -.35)) @ Euler((math.radians(13), math.radians(-11), 0)', 'M.Translation(at(492, 742, -.35)) @ Euler((math.radians(9), math.radians(-8), 0)')
swap('math.radians(-37), 4', 'math.radians(-20), 4')
swap('dens=74, dent=.022, seed=5', 'dens=84, dent=.045, seed=8')
# глаза: уже, злее, внутренний край ниже
swap('a = q * (.10 + .40 * u); w = .040 *', 'a = q * (.12 + .40 * u); w = .036 *'); swap('z = .585 + .045 * u', 'z = .565 + .085 * u')
a = src.index('# --- тело:'); b = src.index('# --- съёмка')
body = '''
def scar(pts, r):                       # рубец по железу
    tube([HEAD @ V(((rad(z) + .004) * math.sin(a), -(rad(z) + .004) * math.cos(a), z)) for a, z in pts], r * S, 'dark', 2, taper=lambda u: .12 + math.sin(math.pi * min(1, u * .97 + .02)) * (1 + .2 * math.sin(u * 37)))
scar([(-.62, 1.10), (-.44, .98), (-.30, .84), (-.20, .78)], .024); scar([(-.50, 1.13), (-.33, 1.02), (-.22, .95)], .013)
scar([(-.50, .40), (-.36, .30), (-.24, .15)], .018); scar([(.30, .42), (.42, .33), (.46, .20)], .012)
def robe(u, v):
    a = -math.pi * .62 + u * math.pi * 1.24; r = 1.5 + 2.2 * v ** .62; fold = .09 * math.sin(a * 11 + 3 * v + 1.5 * math.sin(a * 3)) * min(1, v * 2.5)
    return at(540, 800, .9) + V((math.sin(a) * (r * 1.12 + fold), -math.cos(a) * (r * .5 + fold), -.1 - 2.3 * v ** 1.5))
grid(robe, 260, 90, 'cloth', 62, along=True)
chain([at(1080, 560, -2.2), at(985, 690, -2.9), at(850, 815, -3.3), at(680, 885, -3.5), at(500, 905, -3.6), at(320, 885, -3.5), at(150, 815, -3.3), at(15, 690, -2.9), at(-80, 560, -2.2)], 1.16, .165, 11)

'''
src = src[:a] + body + src[b:]
swap('((52, 0, -58), 3.3, 1.5)', '((50, 0, -54), 3.3, 1.2)')
exec(compile(src, 'icon_model', 'exec'))
