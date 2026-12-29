#!/usr/bin/env python3
"""Портреты и заставка из картинок ChatGPT (art/weight/gpt/) -> assets/weight/faces.webp, art/weight/splash.jpg.
python3 art/weight/faces.py. Чтобы сменить портрет, положи новый файл под тем же именем (квадрат, прозрачный фон)."""
from pathlib import Path
from PIL import Image
here = Path(__file__).parent
NAMES = ['geroy', 'reshetka', 'kolokol', 'klin', 'ventil', 'ship', 'shesternya', 'nakovalnya', 'yakor']   # порядок как в view.gd HELMS
sheet = Image.new('RGBA', (960, 960))
for n, name in enumerate(NAMES):
    face = Image.open(here / 'gpt' / f'{name}.webp').convert('RGBA').resize((318, 318), Image.LANCZOS)      # 1 px поля: соседний портрет не протекает
    sheet.paste(face, (n % 3 * 320 + 1, n // 3 * 320 + 1))
sheet.save(here.parent.parent / 'assets/weight/faces.webp', quality=90, method=6)
Image.open(here / 'gpt/zastavka.webp').convert('RGB').save(here / 'splash.jpg', quality=82, optimize=True, progressive=True)
