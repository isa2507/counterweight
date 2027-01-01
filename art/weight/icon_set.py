"""Ставит значок: python icon_set.py icon_red.png. От 48 точек и мельче свой кадр: маска и глаза, иначе взгляд теряется."""
import sys
from PIL import Image, ImageDraw, ImageEnhance
full = Image.open(sys.argv[1]).convert('RGB'); A = 'assets/weight/'
near = full.copy()                       # круг в мелкий кадр не влезает, поэтому красными становятся глаза
eyes = (160, 496, 548, 592); e = near.crop(eyes).convert('L').point(lambda v: 255 * (v > 90)); near.paste((240, 36, 20), eyes, e)
near = near.crop((85, 285, 645, 845))    # маска целиком, глаза посередине
def face(s):
    if s > 48: return full.resize((s, s), Image.LANCZOS)
    return ImageEnhance.Contrast(near.resize((s, s), Image.LANCZOS)).enhance(1.25)
def mac(s):                              # у Mac значок стоит в поле с закруглением
    k = s * 4; side = round(k * 824 / 1024); at = (k - side) // 2; m = Image.new('L', (k, k), 0)
    ImageDraw.Draw(m).rounded_rectangle([at, at, at + side - 1, at + side - 1], radius=round(side * .225), fill=255)
    o = Image.new('RGBA', (k, k), (0, 0, 0, 0)); o.paste((full if s > 48 else near).resize((side, side), Image.LANCZOS), (at, at)); o.putalpha(m)
    return o.resize((s, s), Image.LANCZOS)
full.resize((512, 512), Image.LANCZOS).quantize(256, dither=Image.Dither.FLOYDSTEINBERG).save(A + 'icon.png', optimize=True)
S = (16, 24, 32, 48, 64, 128, 256); W = [face(s).convert('RGBA') for s in S]
W[-1].save(A + 'icon.ico', sizes=[(s, s) for s in S], append_images=W[:-1])
M = {s: mac(s) for s in (16, 32, 64, 128, 256, 512, 1024)}
import io, struct
body = b''
for tag, s in ((b'icp4', 16), (b'ic11', 32), (b'icp5', 32), (b'ic12', 64), (b'ic07', 128), (b'ic13', 256), (b'ic08', 256), (b'ic14', 512), (b'ic09', 512), (b'ic10', 1024)):
    f = io.BytesIO(); (M[s] if s < 256 else M[s].quantize(256, method=Image.Quantize.FASTOCTREE)).save(f, 'PNG', optimize=True); d = f.getvalue(); body += tag + struct.pack('>I', len(d) + 8) + d
open(A + 'icon.icns', 'wb').write(b'icns' + struct.pack('>I', len(body) + 8) + body)
w = Image.new('RGB', (1100, 330), (60, 62, 68)); x = 10
for s in S[::-1]: w.paste(face(s), (x, 10)); x += s + 14
w.paste(M[256], (x, 10), M[256]); w.paste(face(32).resize((192, 192), Image.NEAREST), (x + 270, 10)); w.save('build/work/set.png')
