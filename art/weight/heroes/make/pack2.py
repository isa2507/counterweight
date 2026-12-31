# pack2.py ИГРА : сундук, гиря, а когда готовы портреты - лица, портреты, ядра
import sys,os,importlib.util
from PIL import Image
G=sys.argv[1]; sys.argv=['pack.py',G]; sp=importlib.util.spec_from_file_location('pack','pack.py'); p=importlib.util.module_from_spec(sp); sp.loader.exec_module(p)
s,o,c,t=[Image.open('chest/%s.png'%k) for k in 'soct']; c=c.crop(c.getbbox()); c.thumbnail((300,300),Image.LANCZOS); S=s.getbbox(); Q=o.getbbox()
s,o=s.crop(S),o.crop(Q); W=s.width+o.width+c.width+12; H=max(s.height,o.height)+4; im=Image.new('RGBA',(W,H)); xs=[]; x=2
for q in(s,o,c): im.paste(q,(x,2)); xs.append((x,2,q.width,q.height)); x+=q.width+4
f=p.P+'chests.webp'; im.save(f,quality=90,method=6); p.keep(f)
t=t.crop(t.getbbox()); k=max(t.size); z=Image.new('RGBA',(k,k)); z.paste(t,((k-t.width)//2,(k-t.height)//2)); f=p.R+'chest.webp'; z.resize((256,256),Image.LANCZOS).save(f,quality=90,method=6); p.keep(f)
open(G+'/weight/parts.gd','w').write('class_name WeightParts\nextends RefCounted\n## Где на листе poster/chests лежат сундук закрытый, сундук открытый и гиря. Пишет art/weight/heroes/make/pack2.py.\nconst CHEST := [%s]\n'%', '.join('Rect2(%d, %d, %d, %d)'%q for q in xs))
print(im.size,xs)

