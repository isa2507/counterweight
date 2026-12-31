#!/usr/bin/env python3
"""Заставка загрузки в браузере из картинки ChatGPT -> art/weight/splash.jpg. python3 art/weight/splash.py"""
from pathlib import Path
from PIL import Image
here = Path(__file__).parent
Image.open(here / 'gpt/zastavka.webp').convert('RGB').save(here / 'splash.jpg', quality=82, optimize=True, progressive=True)
