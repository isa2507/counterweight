"""Проверка вида: маленькая сцена с игровой камеры. look.py out.png [px] [spp]"""
import sys; sys.path.insert(0, __file__.rsplit('/', 1)[0])
from props import *
out = sys.argv[1]; px = int(sys.argv[2]) if len(sys.argv) > 2 else 110; spp = int(sys.argv[3]) if len(sys.argv) > 3 else 48
fresh(); studio()
G = ["..x.#.x", "x..c...", ".#.1.x.", "..2.3#x", ".x....."]
W, H = len(G[0]), len(G); r = random.Random(4)
for y in range(H):
    for x in range(W):
        X, Y = x - W // 2, H // 2 - y; move(floor_tile(r.randrange(4), dark=(x + y) % 2 == 1), X, Y); ch = G[y][x]
        if ch == 'x': move(crate(x + y * 7, f'{CACHE}/fig{(x + y) % 3}.png'), X, Y)
        if ch == '#': move(insulator(), X, Y)
        if ch == 'c': move(coil(), X, Y)
        if ch in '123': move(pickup(int(ch) - 1), X, Y)
camera(0, 0.05, W + .4, H + 1.0, px); shoot(out, spp)
