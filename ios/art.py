#!/usr/bin/env python3
"""Иконка и заставка приложения из нашей гравюры: python3 ios/art.py (нужен Pillow)."""
from pathlib import Path
from PIL import Image
root = Path(__file__).resolve().parent.parent
cover = Image.open(root / 'assets/weight/cover.webp').convert('RGB')
side = 690
x, y = 965, 22
cover.crop((x, y, x + side, y + side)).resize((1024, 1024), Image.LANCZOS).save(root / 'ios/icon.png', optimize=True)
Image.open(root / 'art/weight/splash.jpg').convert('RGB').quantize(200, dither=Image.Dither.NONE).save(root / 'ios/splash.png', optimize=True)
