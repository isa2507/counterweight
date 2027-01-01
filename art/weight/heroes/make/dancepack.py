# dancepack.py ИГРА : кадры танцев на листы poster/dance_кто_N.webp и таблица weight/dance_map.gd
import sys,os,glob,base64,numpy as np
from PIL import Image
from moves import FRAMES
G=sys.argv[1]; P=G+'/assets/weight/poster/'; WHO='ringer diver clock saw convict porc jester buoy'.split(); tab=[]; total=0
N=int(os.environ.get('N') or open(G+'/weight/dance.gd').read().split('const COUNT := ')[1].split()[0])      # сколько танцев в игре
for w in WHO:
    for k in range(N):
        if os.environ.get('PART') and not os.path.exists('dn/%s_%d_%02d.png'%(w,k,FRAMES[str(k)]-1)): tab+=[(0,0,0,0,0,0)]*FRAMES[str(k)]; continue      # проба, пока снято не всё
        F=[Image.open('dn/%s_%d_%02d.png'%(w,k,i)) for i in range(FRAMES[str(k)])]; B=[f.getchannel('A').point(lambda v:255 if v>6 else 0).getbbox() for f in F]
        x=y=h=0; W=2048; at=[]
        for b in B:
            a,c=b[2]-b[0],b[3]-b[1]
            if x+a+2>W: x=0; y+=h+2; h=0
            at.append((x,y)); x+=a+2; h=max(h,c)
        im=Image.new('RGBA',(W,(y+h+3)//4*4))
        for f,b,q in zip(F,B,at): im.paste(f.crop(b),q); tab.append((*q,b[2]-b[0],b[3]-b[1],b[0]-F[0].width//2,b[1]-F[0].height//2))
        f=P+'dance_%s_%d.webp'%(w,k); im.save(f,quality=int(os.environ.get('Q','66')),method=6,alpha_quality=80); total+=os.path.getsize(f)
        if not os.path.exists(f+'.import'): open(f+'.import','w').write('[remap]\n\nimporter="keep"\n')
open(G+'/weight/dance_map.gd','w').write('class_name DanceMap\nextends RefCounted\n## Где на листах лежит каждый кадр танца: x, y, ширина, высота, сдвиг от середины клетки. Пишет art/weight/heroes/make/dancepack.py\nconst FRAMES := [%s]\nconst AT := "%s"\n'%(', '.join(str(FRAMES[str(k)]) for k in range(N)),base64.b64encode(np.array(tab,'<i2').tobytes()).decode()))
print('листы',total//1024,'КБ')
