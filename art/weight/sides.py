#!/usr/bin/env python3
"""Заставка и края арен из картинок ChatGPT (art/weight/gpt/) -> assets/weight/sides.webp, art/weight/splash.jpg.
python3 art/weight/sides.py. Портреты и кубки меню складывает art/weight/menu/pack.py, лица для боя - desk.py."""
from pathlib import Path
from PIL import Image
here = Path(__file__).parent
game = here.parent.parent / 'assets/weight'
sides = Image.new('RGB', (5 * 128, 1024))                  # левый край карты, порядок как в WeightLadder.ARENAS; правый - он же в зеркале
for n, name in enumerate(['01-dvor', '05-gorn', '03-ceh', '02-dok', '04-led']):
    sides.paste(Image.open(here / 'gpt' / f'map-{name}.webp').convert('RGB').resize((1024, 1024), Image.LANCZOS).crop((0, 0, 128, 1024)), (n * 128, 0))
sides.save(game / 'sides.webp', quality=88, method=6)
Image.open(here / 'gpt/zastavka.webp').convert('RGB').save(here / 'splash.jpg', quality=82, optimize=True, progressive=True)
