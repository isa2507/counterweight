"""Красный круг с заставки: печать под выбитым и фон портретов. Рисуется кодом, запуск: python art/weight/seal.py"""
import os
import numpy as np
from PIL import Image, ImageFilter

N = 512
rng = np.random.default_rng(7)
here = os.path.dirname(os.path.abspath(__file__))


def grain(size, blur):
    a = Image.fromarray((rng.random((size, size)) * 255).astype('uint8')).resize((N * 2, N * 2), Image.BICUBIC).filter(ImageFilter.GaussianBlur(blur))
    a = np.asarray(a, float)
    return (a - a.mean()) / a.std()


y, x = np.mgrid[0:N * 2, 0:N * 2] - N + 0.5
r = np.hypot(x, y)
edge = N * 0.95 + grain(48, 6) * 0.7                       # край чуть неровный, как у оттиска
body = np.clip((edge - r) / 2.0, 0, 1)
worn = (grain(26, 14) + 0.55 * grain(420, 0.6)) > 2.25      # потёртости пятнами, внутри них мелкая крошка
dust = grain(700, 0.5) > 3.1
ink = np.clip(1 - worn * 0.85 - dust * 0.7, 0, 1)
tone = 1 + 0.035 * grain(300, 1.0) + 0.03 * grain(20, 20)
rgb = np.stack([np.clip(c * tone, 0, 255) for c in (226, 36, 18)], -1)
out = np.dstack([rgb, body * ink * 255]).astype('uint8')
Image.fromarray(out, 'RGBA').resize((N, N), Image.LANCZOS).save(os.path.join(here, '../../assets/weight/seal.webp'), quality=82, method=6)
