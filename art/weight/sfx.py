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
