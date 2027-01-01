"""Значок из снимков icon_model.py той же гравюрой, что и заставка. python icon.py папка_снимков куда [вид]
Вид: red - чёрный лист и красный круг, как на заставке; night - почти всё в темноте, горят только глаза."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
here = Path(__file__).resolve().parent; src = (here / 'splash.py').read_text(encoding='utf-8'); LOOK = sys.argv[3] if len(sys.argv) > 3 else 'red'
def swap(a, b):
    global src
    assert a in src, a
    src = src.replace(a, b)
swap('WW / 1860', 'WW / 1000'); swap("Path(__file__).resolve().parent", "None")
swap('want = 7.4 * Q', 'want = 9.5 * Q'); swap('(1.9 + .5', '(2.7 + .6'); swap('< 3.2 * Q', '< 5.0 * Q')
swap('np.hypot(xx - 1311, yy - 380) < 483', 'np.hypot(xx - 515, yy - 455) < 440')
if LOOK == 'night':
    swap('tone = np.clip(light / .82, 0, 1.2)', 'tone = np.clip(light / .82, 0, 1.2) * np.clip(1.10 - .55 * np.clip((np.mgrid[0:HH, 0:WW][1] / WW - .25) / .5, 0, 1), 0, 1)')
    swap('disc = np.hypot(xx - 515, yy - 455) < 440 +', 'disc = np.hypot(xx - 515, yy - 455) < 0 +')
    swap('img *= (1 + paper', "eye = soft((kind == 3) & on); img = img * (1 - eye) + RED * eye\nimg *= (1 + paper")
src = src[:src.index('full = Image')]
exec(compile(src, 'icon', 'exec'))
Image.fromarray(img.clip(0, 255).astype('u1')).resize((1024, 1024), Image.LANCZOS).save(Path(sys.argv[2]) / ('icon_%s.png' % LOOK))
