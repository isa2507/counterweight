#!/usr/bin/env python3
"""Прицел-курсор боя на компьютере -> assets/weight/rich/cursor.webp. python3 art/weight/cursor.py"""
from pathlib import Path
import math
from PIL import Image, ImageChops, ImageDraw, ImageFilter
here = Path(__file__).parent
out = here.parent.parent / 'assets/weight/rich'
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
