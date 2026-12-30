"""Звуки «Противовеса»: железо, цепь, жар. python art/weight/sfx.py -> assets/weight/*.wav"""
import numpy as np, os, wave
R = 22050; O = os.path.join(os.path.dirname(__file__), '../../assets/weight/'); rng = np.random.default_rng(3)
T = lambda s: np.arange(int(R * s)) / R
def bell(s, f, k, parts=(1, 1.47, 2.09, 2.56, 3.93, 5.4), damp=1.0):          # негармонические обертоны: ударили по железу
    t = T(s); return sum(np.sin(2 * np.pi * f * p * t + i) * np.exp(-t * k * (1 + damp * i)) / (1 + .55 * i) for i, p in enumerate(parts))
def noise(s, lo, hi):
    n = int(R * s); q = np.fft.rfft(rng.standard_normal(n)); f = np.fft.rfftfreq(n, 1 / R); q[(f < lo) | (f > hi)] = 0; x = np.fft.irfft(q, n); return x / abs(x).max()
def env(s, a, k): t = T(s); return np.minimum(1, t / a) * np.exp(-t * k)
def low(s, f0, f1, k): t = T(s); return np.sin(2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-t * 22)) / R) * np.exp(-t * k)
def add(*xs): n = max(map(len, xs)); y = np.zeros(n); [y.__setitem__(slice(0, len(x)), y[:len(x)] + x) for x in xs]; return y
def late(x, s): return np.concatenate([np.zeros(int(R * s)), x])
def save(name, x, g=.9):
    x = np.tanh(1.3 * x / abs(x).max()); x = x / abs(x).max() * g; x[-200:] *= np.linspace(1, 0, 200)
    with wave.open(O + name + '.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype('<i2').tobytes())
save('grab', add(.8 * bell(.22, 520, 26), .6 * noise(.05, 1500, 8000) * env(.05, .001, 90), late(.5 * bell(.14, 760, 34), .045)))
save('throw', add(noise(.34, 300, 3800) * env(.34, .02, 12), .7 * low(.25, 260, 80, 14)))
save('hit', add(1.1 * low(.5, 190, 46, 9), .8 * bell(.6, 190, 9), .9 * noise(.12, 400, 9000) * env(.12, .001, 42)))
save('heavy', add(1.4 * low(.8, 240, 34, 6), .9 * bell(.9, 132, 6), noise(.3, 200, 9000) * env(.3, .001, 20), late(.35 * bell(.4, 900, 12), .03)))
save('bounce', add(.8 * bell(.28, 330, 20), .5 * low(.12, 200, 90, 30)))
save('clank', add(.7 * bell(.12, 880, 42), .3 * noise(.03, 2000, 9000) * env(.03, .001, 120)))
save('clash', add(bell(.7, 620, 8), .7 * bell(.6, 437, 10), .8 * noise(.1, 1500, 10000) * env(.1, .001, 50), .6 * low(.25, 220, 70, 14)))
save('steal', add(bell(.4, 1180, 13, (1, 1.5, 2.02)), late(bell(.4, 1570, 13, (1, 1.5, 2.02)), .06), .4 * noise(.12, 900, 6000) * env(.12, .01, 28)))
save('perfect', add(bell(.6, 1318, 8, (1, 2.0, 3.01, 4.2)), .5 * bell(.3, 659, 14)))
save('hook', add(.9 * bell(.3, 240, 16), .4 * noise(.2, 800, 5000) * env(.2, .01, 20)))
save('pick', add(bell(.5, 784, 9, (1, 2, 3)), late(bell(.5, 1175, 9, (1, 2, 3)), .08)))
save('wave', add(bell(1.2, 196, 3.2), .5 * bell(1.2, 294, 3.5)))
save('press', add(noise(1.1, 40, 700) * np.minimum(1, T(1.1) / .2) * np.exp(-np.maximum(0, T(1.1) - .7) * 9), late(1.2 * low(.4, 120, 34, 8), .72)))
save('out', add(1.5 * low(1.3, 300, 28, 3.6), noise(.8, 80, 5000) * env(.8, .002, 6), .8 * bell(1.3, 98, 3.5)))
save('miss', .6 * noise(.16, 500, 2600) * env(.16, .02, 24), .5)
# вторая версия боя: ящики, котлы, цепь
save('wood', add(1.0 * low(.2, 210, 70, 20), .9 * noise(.22, 250, 3200) * env(.22, .001, 22), late(.5 * noise(.12, 800, 5000) * env(.12, .001, 40), .05), late(.35 * noise(.1, 500, 4000) * env(.1, .001, 45), .11)))
save('crack', add(.8 * noise(.09, 400, 4200) * env(.09, .001, 50), .5 * low(.1, 300, 120, 36)), .7)
save('scrape', add(.5 * noise(.08, 1800, 7000) * env(.08, .002, 45), .4 * bell(.09, 1100, 50)), .5)
save('hiss', noise(.8, 1800, 9500) * np.minimum(1, T(.8) / .5) * (1 + .35 * np.sin(2 * np.pi * 21 * T(.8))), .6)
save('blast', add(1.7 * low(1.2, 260, 26, 3.8), 1.1 * noise(.9, 60, 6500) * env(.9, .002, 6.5), .5 * bell(1.0, 150, 5), late(.5 * noise(.7, 1500, 9000) * env(.7, .05, 6), .08)))
save('snap', add(1.0 * bell(.5, 880, 11, (1, 1.32, 1.93, 2.7, 3.6)), .9 * noise(.08, 1500, 10000) * env(.08, .001, 50), late(.5 * bell(.25, 1500, 22), .07), late(.4 * bell(.2, 1900, 26), .13), .8 * low(.3, 240, 60, 13)))
save('shield', add(bell(.8, 990, 6, (1, 1.5, 2.25, 3.0)), .7 * low(.3, 200, 70, 14), .4 * noise(.05, 2000, 9000) * env(.05, .001, 80)))
save('curse', add(sum(np.sin(2 * np.pi * np.cumsum(f * (1 - .35 * T(.7))) / R) * np.exp(-T(.7) * 4) for f in (311, 330, 466)), .3 * noise(.5, 300, 1800) * env(.5, .1, 6)), .7)
save('yank', add(.9 * noise(.22, 500, 5000) * np.minimum(1, T(.22) / .12) * np.exp(-np.maximum(0, T(.22) - .14) * 40), late(.6 * bell(.2, 640, 26), .02), late(.4 * bell(.16, 820, 30), .08)))
save('land', add(1.0 * low(.22, 150, 48, 17), .4 * noise(.08, 200, 1800) * env(.08, .001, 45)), .7)
save('white', add(bell(.7, 523, 7, (1, 1.5, 2.0, 3.0)), .5 * noise(.5, 1500, 8000) * np.minimum(1, T(.5) / .4)), .7)
# музыка: петля 8 тактов, 132 удара в минуту. Слой 1 - ход, слой 2 - жар; играют в такт, второй подмешивается
BPM = 132; B = 60 / BPM; LEN = int(R * B * 32)
def loop(*hits):
    y = np.zeros(LEN)
    for at, x, g in hits:
        i = int(at * B * R) % LEN; idx = (i + np.arange(len(x))) % LEN; np.add.at(y, idx, x * g)
    return y
kick = low(.34, 170, 42, 11); tom = add(low(.3, 210, 82, 12), .15 * noise(.05, 300, 3000) * env(.05, .001, 60)); hat = noise(.05, 5000, 10500) * env(.05, .001, 90)
anvil = bell(.35, 1040, 16, (1, 1.47, 2.09, 2.56)); chain = noise(.09, 2500, 8000) * env(.09, .004, 45); snare = add(.8 * noise(.2, 700, 7000) * env(.2, .001, 22), .7 * low(.14, 260, 150, 24))
def drone(f, s, cut):
    t = T(s); x = sum(np.sin(2 * np.pi * f * k * t + k) / k ** cut for k in range(1, 9)) * (1 + .25 * np.sin(2 * np.pi * t / (B * 2))); return x * np.minimum(1, t / .02) * np.minimum(1, (s - t) / .06)
roots = [55, 55, 65.4, 49]                                                    # ля, ля, до, соль
L1 = []; L2 = []
for b in range(8):
    o = b * 4; f = roots[b // 2]
    for k in (0, 1.5, 2, 3.5 if b % 2 else 3): L1.append((o + k, kick, .95))
    for k in (.75, 2.75): L1.append((o + k, tom, .55))
    for k in np.arange(0, 4, .5): L1.append((o + k + .25, chain, .10))
    L1.append((o + 3, anvil, .13)); L1.append((o, drone(f, B * 4, 1.5), .17))
    for k in (1, 3): L2.append((o + k, snare, .5))
    for k in np.arange(0, 4, .25): L2.append((o + k, hat, .16 if k % .5 else .24))
    for i, k in enumerate((0, .5, .75, 1.5, 2, 2.5, 2.75, 3.5)): L2.append((o + k, drone(f * 2 * (1, 1, 1.5, 1, 1.2, 1, 1.5, 1.33)[i], B * .42, .9), .26))
    if b % 4 == 3: L2 += [(o + 3 + i * .25, tom, .55 + .1 * i) for i in range(4)]
def raw(name, x, g):
    x = np.tanh(1.1 * x / abs(x).max()); x = x / abs(x).max() * g
    with wave.open(O + name + '.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype('<i2').tobytes())
raw('music_1', loop(*L1), .85); raw('music_2', loop(*L2), .85)
save('steam', add(noise(.62, 1400, 9800) * np.minimum(1, T(.62) / .015) * np.exp(-T(.62) * 5.5), .5 * noise(.3, 200, 1200) * env(.3, .004, 14)), .7)
save('post', add(1.0 * low(.24, 330, 120, 15), .7 * bell(.34, 392, 15, (1, 2.0, 2.9)), .5 * noise(.09, 300, 2600) * env(.09, .001, 45), late(.35 * bell(.2, 590, 22, (1, 2.0)), .05)))      # швартовая тумба: канат пружинит
# Удар, который ломает. Динамик телефона почти не играет ниже 200 Гц, поэтому вес держат средние частоты 250-2500, низ только добавка.
def crunch(s, k, lo=280, hi=2600): return noise(s, lo, hi) * env(s, .001, k) * (1 + .8 * (rng.random(int(R * s)) > .93))
def rain(n, a, b): return add(*[late((.10 + .22 * rng.random()) * bell(.13, 500 + 1500 * rng.random(), 40), a + (b - a) * rng.random() ** 1.5) for _ in range(n)])      # обломки брони по полу
save('smash', add(1.5 * crunch(.20, 24), .9 * noise(.02, 900, 9000) * env(.02, .0005, 160), 1.1 * low(.4, 620, 190, 12), .45 * low(.6, 210, 42, 8), .8 * bell(.5, 246, 11, (1, 1.38, 1.93, 2.61, 3.4)), late(.7 * crunch(.16, 30, 500, 4200), .045), .8 * rain(7, .08, .42)))
save('ruin', add(1.7 * crunch(.34, 13, 220, 2400), 1.1 * noise(.03, 700, 9000) * env(.03, .0005, 120), 1.4 * low(.6, 700, 170, 8), .6 * low(1.2, 230, 30, 4), 1.0 * bell(1.1, 164, 5, (1, 1.38, 1.93, 2.61, 3.4, 4.7)), late(1.1 * crunch(.30, 15, 300, 3600), .07), late(.8 * noise(.55, 500, 5200) * env(.55, .002, 8), .10), 1.1 * rain(16, .14, .95)))
save('slam', add(1.3 * crunch(.16, 30, 200, 1700), 1.0 * low(.32, 460, 150, 14), .5 * bell(.3, 208, 16), late(.5 * noise(.2, 400, 3000) * env(.2, .002, 20), .03), .5 * rain(4, .06, .3)))
