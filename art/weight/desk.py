#!/usr/bin/env python3
"""Экран боя на компьютере: круглые лица бойцов и прицел-курсор -> assets/weight/rich/heads.webp, cursor.webp.
python3 art/weight/desk.py"""
from pathlib import Path
import math
from PIL import Image, ImageChops, ImageDraw, ImageFilter
here = Path(__file__).parent
out = here.parent.parent / 'assets/weight/rich'
NAMES = ['geroy', 'reshetka', 'kolokol', 'klin', 'ventil', 'ship', 'shesternya', 'nakovalnya', 'yakor']   # порядок как в view.gd HELMS
N = 192                                                    # клетка листа
SHOT = {'ship': (0.5, 0.40, 0.84), 'shesternya': (0.5, 0.37, 0.72), 'kolokol': (0.5, 0.345, 0.70), 'ventil': (0.5, 0.36, 0.66), 'nakovalnya': (0.5, 0.36, 0.72), 'yakor': (0.5, 0.36, 0.74), 'klin': (0.5, 0.36, 0.72), 'reshetka': (0.5, 0.37, 0.70)}

back = Image.new('RGB', (N * 2, N * 2))                    # за лицом жар литейки: снизу тепло, сверху темно
px = back.load()
for y in range(N * 2):
    for x in range(N * 2):
        u, v = x / (2 * N) - 0.5, y / (2 * N) - 0.5
        glow = max(0.0, 1.0 - math.hypot(u * 1.1, v - 0.42) / 0.78) ** 1.6
        px[x, y] = (int(34 + 118 * glow), int(28 + 42 * glow), int(32 + 14 * glow))
disc = Image.new('L', (N * 4, N * 4), 0)
ImageDraw.Draw(disc).ellipse([8, 8, N * 4 - 9, N * 4 - 9], fill=255)
disc = disc.resize((N, N), Image.LANCZOS)
sheet = Image.new('RGBA', (N * len(NAMES), N))
for n, name in enumerate(NAMES):
    src = Image.open(here / 'gpt' / f'{name}.webp').convert('RGBA')
    cx, cy, w = SHOT.get(name, (0.5, 0.36, 0.74))
    s = src.width
    box = tuple(round(v * s) for v in (cx - w / 2, cy - w / 2, cx + w / 2, cy + w / 2))
    bust = src.crop(box).resize((N * 2, N * 2), Image.LANCZOS)
    face = back.copy().convert('RGBA')
    face.alpha_composite(bust)
    face = face.convert('RGB').resize((N, N), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.6, 70, 2))
    face = face.convert('RGBA')
    face.putalpha(disc)
    sheet.paste(face, (n * N, 0))
sheet.save(out / 'heads.webp', quality=90, method=6)

HOT = [(239, 230, 216), (240, 82, 44), (255, 154, 53), (255, 246, 226)]      # как в view.gd POWER
C, K = 128, 4
cur = Image.new('RGBA', (C * 4, C))
for lv in range(4):
    line = Image.new('L', (C * K, C * K), 0)
    d = ImageDraw.Draw(line)
    m = C * K / 2
    def at(a, r): return (m + math.cos(a) * r * K, m + math.sin(a) * r * K)
    for q in range(4):                                       # четыре риски и точка: центр виден всегда
        a = q * math.pi / 2
        d.line([at(a, 14), at(a, 30)], fill=255, width=8 * K)
    d.ellipse([m - 5 * K, m - 5 * K, m + 5 * K, m + 5 * K], fill=255)
    for q in range(lv):                                      # сколько дуг, такая и сила
        a = -90 + q * 120
        d.arc([m - 48 * K, m - 48 * K, m + 48 * K, m + 48 * K], a + 9, a + 111, fill=255, width=10 * K)
    small = line.resize((C, C), Image.LANCZOS)
    edge = line.filter(ImageFilter.GaussianBlur(2.2 * K)).resize((C, C), Image.LANCZOS).point(lambda v: min(255, int(v * 3.2)))
    edge = ImageChops.lighter(edge, small)
    cell = Image.new('RGBA', (C, C), (18, 13, 15, 0))
    cell.putalpha(edge.point(lambda v: int(v * 0.86)))
    cell.alpha_composite(Image.merge('RGBA', [Image.new('L', (C, C), c) for c in HOT[lv]] + [small]))
    cur.paste(cell, (lv * C, 0))
cur.save(out / 'cursor.webp', lossless=True, method=6)
print('heads', (out / 'heads.webp').stat().st_size // 1024, 'КБ, cursor', (out / 'cursor.webp').stat().st_size // 1024, 'КБ')
