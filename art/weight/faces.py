#!/usr/bin/env python3
"""Портреты, заставка, кубки и края арен из картинок ChatGPT (art/weight/gpt/) -> assets/weight/faces.webp, cups.webp, sides.webp, art/weight/splash.jpg.
python3 art/weight/faces.py. Чтобы сменить портрет, положи новый файл под тем же именем (квадрат, прозрачный фон)."""
from pathlib import Path
from PIL import Image
here = Path(__file__).parent
NAMES = ['geroy', 'reshetka', 'kolokol', 'klin', 'ventil', 'ship', 'shesternya', 'nakovalnya', 'yakor']   # порядок как в view.gd HELMS
sheet = Image.new('RGBA', (960, 960))
for n, name in enumerate(NAMES):
    face = Image.open(here / 'gpt' / f'{name}.webp').convert('RGBA').resize((318, 318), Image.LANCZOS)      # 1 px поля: соседний портрет не протекает
    sheet.paste(face, (n % 3 * 320 + 1, n // 3 * 320 + 1))
game = here.parent.parent / 'assets/weight'
sheet.save(game / 'faces.webp', quality=90, method=6)
cups = Image.new('RGBA', (5 * 256, 256))
for n, name in enumerate(['01-dvor', '02-dok', '03-ceh', '04-led', '05-gorn']):
    cups.paste(Image.open(here / 'gpt' / f'cup-{name}.webp').convert('RGBA').resize((254, 254), Image.LANCZOS), (n * 256 + 1, 1))
cups.save(game / 'cups.webp', quality=90, method=6)
sides = Image.new('RGB', (5 * 128, 1024))                  # левый край карты, порядок как в WeightLadder.ARENAS; правый - он же в зеркале
for n, name in enumerate(['01-dvor', '05-gorn', '03-ceh', '02-dok', '04-led']):
    sides.paste(Image.open(here / 'gpt' / f'map-{name}.webp').convert('RGB').resize((1024, 1024), Image.LANCZOS).crop((0, 0, 128, 1024)), (n * 128, 0))
sides.save(game / 'sides.webp', quality=88, method=6)
Image.open(here / 'gpt/zastavka.webp').convert('RGB').save(here / 'splash.jpg', quality=82, optimize=True, progressive=True)
