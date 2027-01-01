# bake.py листы|полы|план|свет папка_с_листами : готовые рисунки цеха для игры. Запуск из /opt/bl/v/bin/python, из корня хранилища.
#   листы: rich/stan_N.webp (станки) и новые ящики, рамка ловушки в rich/kit_N.webp    полы: rich/pol_N.webp
#   план: где на картах 39x23 стоят станки, пишет PLANT в weight/fields.gd              свет: rich/svet_A_M.webp и svet_k.webp (кампания)
import sys,re,json,numpy as np
from concurrent.futures import ProcessPoolExecutor as Pool
from PIL import Image,ImageDraw
from scipy.ndimage import gaussian_filter as G, zoom, map_coordinates as MC
R='assets/weight/rich/'; WHAT=sys.argv[1]; DIR=sys.argv[2] if len(sys.argv)>2 else ''
SIZE={0:(3,3),1:(4,2),2:(3,2),3:(3,3),4:(2,1)}      # печь, паровая машина, груз, молот, насос
TALL={0:.95,1:.75,2:.9,3:1.2,4:.7}
def save(im,name,q=90): im.save(R+name+'.webp',quality=q,method=6)
def sheets(n):
    im=Image.open(DIR+'/stan%d.png'%n).convert('RGBA'); k=im.width/12; save(im.crop((0,0,im.width,int(6.7*k))).resize((1680,938),Image.LANCZOS),'stan_%d'%n)
    kit=Image.open(R+'kit_%d.webp'%n).convert('RGBA'); px=320/1.55
    def cut(cx,cy,s=1.0): h=.775/s*k; return im.crop((round(cx*k-h),round(cy*k-h),round(cx*k+h),round(cy*k+h))).resize((320,320),Image.LANCZOS)
    for slot,(cx,cy) in {1:(9.5,3.53),2:(11.0,3.53),3:(11.0,5.06)}.items(): kit.paste(cut(cx,cy),((slot%3)*320,slot//3*320))
    f=cut(4.4,5.97)
    a=np.asarray(f).copy(); yy,xx=np.mgrid[0:320,0:320]; a[(abs(xx-160)>112)|(abs(yy-160)>112)]=0; f=Image.fromarray(a)
    for slot in(5,6): box=((slot%3)*320,slot//3*320); t=kit.crop((*box,box[0]+320,box[1]+320)); t.alpha_composite(f); kit.paste(t,box)
    save(kit,'kit_%d'%n,92)
N=120; W,H=15*N,9*N
def noise(s,seed):
    k=max(1,s*N/2); a=zoom(np.random.RandomState(seed).rand(int(H/k)+4,int(W/k)+4),k,order=3)[:H,:W]; return (a-a.mean())/a.std()
FLOOR=[(86,72,82),(112,84,74),(102,102,110),(78,104,97),(98,122,142)]
def floor(n):
    rs=np.random.RandomState(20+n); n1,n2,n3=noise(5,n*10+1),noise(1.2,n*10+2),noise(.25,n*10+3); im=Image.new('L',(W,H),0); d=ImageDraw.Draw(im); tone=np.zeros((H,W),np.float32); slabs=[]
    rows=[1.0]*9 if n==3 else [2.5,2,2.5,2]; y=0
    for r,h in enumerate(rows):
        xs=[0]; 
        while xs[-1]<15: xs.append(min(15,xs[-1]+(rs.uniform(3.5,6) if n==3 else rs.uniform(2.6,4.2))))
        if 15-xs[-2]<1.4: xs.pop(-2)
        for a,b in zip(xs,xs[1:]): slabs.append((a,y,b,y+h)); tone[int(y*N):int((y+h)*N),int(a*N):int(b*N)]=rs.uniform(-1,1)
        y+=h
    for a,t,b,u in slabs: d.rectangle([a*N,t*N,b*N,u*N],outline=255,width=4)
    thin=Image.new('L',(W,H),0); d2=ImageDraw.Draw(thin)
    if n in(0,4):                                    # трещины в камне и во льду
        for i in range(16):
            x,y=rs.uniform(0,W),rs.uniform(0,H); g=rs.uniform(0,6.28)
            for j in range(rs.randint(3,7)): q=(x+np.cos(g)*rs.uniform(20,60),y+np.sin(g)*rs.uniform(20,60)); d2.line([(x,y),q],fill=255,width=3); x,y=q; g+=rs.uniform(-.9,.9)
    if n==3:                                         # доски: волокна
        for i in range(260): x,y=rs.uniform(0,W),rs.uniform(0,H); d2.line([(x,y),(x+rs.uniform(40,220),y)],fill=int(rs.uniform(40,120)),width=2)
    seam=MC(np.asarray(im)/255.,np.mgrid[0:H,0:W]+np.stack([n3,n2])*1.2,order=1); th=np.asarray(thin)/255.
    rgb=np.array(FLOOR[n],float)+(tone*6+n1*4+n2*2.2+n3*1.5)[...,None]*np.array((1,.97,.92))
    yy,xx=np.mgrid[0:H,0:W]; pt=Image.new('L',(W,H),0); d=ImageDraw.Draw(pt)          # разметка: круг в середине и линии проходов
    d.ellipse([(7.5-2.6)*N,(4.5-2.6)*N,(7.5+2.6)*N,(4.5+2.6)*N],outline=255,width=12); d.rectangle([0,1.2*N,3.4*N,1.2*N+11],fill=255); d.rectangle([3.4*N-11,1.2*N,3.4*N,3.3*N],fill=255); d.rectangle([11.6*N,7.6*N,15*N,7.6*N+11],fill=255); d.rectangle([11.6*N,5.6*N,11.6*N+11,7.6*N],fill=255)
    paint=np.asarray(pt)/255.*((n3*.6+n2+.45)>0)*.26; rgb=rgb*(1-paint[...,None])+np.array((196,186,166))*paint[...,None]
    oil=np.clip((noise(1.6,n*10+8)*.9+noise(.5,n*10+9)*.22-1.55)*3,0,1); rgb*=(1-.26*oil)[...,None]
    ph=(xx*.42+yy*.91)/9+n3*.10; tri=np.abs(ph%1-.5)*2; near=G(seam,12); near/=near.max(); rgb[(tri<near*.9-.22)&(n2>.15)]*=.72
    rgb*=(1-.68*np.clip(seam*1.3,0,1))[...,None]*(1-.42*th)[...,None]; rgb+=(np.roll(seam,5,0)*(1-seam))[...,None]*12
    for a,t,b,u in slabs:
        for x in(a+.2,b-.2):
            for v in(t+.2,u-.2): q=np.hypot(xx-x*N,yy-v*N)/N; rgb[q<.05]*=.5; rgb[(q<.05)&(xx-x*N+yy-v*N<-2)]+=34
    save(Image.fromarray(rgb.clip(0,255).astype('u1')),'pol_%d'%n,88)
SETS=[(0,1,3,4),(0,1,4,3),(1,3,0,4),(2,2,1,4),(0,3,2,4)]; STARTS=[(13,1),(2,5)]
def maps():
    s=open('weight/fields.gd',encoding='utf-8').read(); rows=re.findall(r'"([x._#OsP~R]{20})"',s[s.index('HUGE'):]); return s,[[rows[(a*3+m)*12:(a*3+m)*12+12] for m in range(3)] for a in range(5)]
def solids(rows,plan):
    g=np.zeros((23,39),int)
    for y in range(12):
        for x in range(20):
            if rows[y][x] in '#OP': 
                for X in(x,38-x):
                    for Y in(y,22-y): g[Y,X]=1
    for k,x,y in plan:
        w,h=SIZE[k]
        for X in(x,39-x-w):
            for Y in(y,23-y-h): g[Y:Y+h,X:X+w]=2
    return g
def dead(rows,p):                                    # клетка, откуда один выход
    g=np.pad(solids(rows,p)>0,1,constant_values=True); free=~g; ways=free[:-2,1:-1].astype(int)+free[2:,1:-1]+free[1:-1,:-2]+free[1:-1,2:]
    return bool((free[1:-1,1:-1]&(ways<2)).any())
def crowd(rows,p):                                   # занято клеток, если выпадут все ящики; вплотную к станку ящиков нет
    g=solids(rows,p); near=np.zeros((25,41),bool); m=np.pad(g==2,1)
    for dy in(-1,0,1):
        for dx in(-1,0,1): near|=np.roll(m,(dy,dx),(0,1))
    box=np.array([[rows[min(y,22-y)][min(x,38-x)] in 'x.' for x in range(39)] for y in range(23)])
    return int((g>0).sum()+(box&~near[1:-1,1:-1]&(g==0)).sum())
def plan():
    s,M=maps(); out=[]
    for a in range(5):
        out.append([])
        for m in range(3):
            rows=M[a][m]; rs=np.random.RandomState(a*10+m); best=None
            def fits(k,x,y):
                w,h=SIZE[k]; cells=[(X,Y) for Y in range(y,y+h) for X in range(x,x+w)]; ring=[(X,Y) for Y in range(y-1,y+h+1) for X in range(x-1,x+w+1) if 0<=X<20 and 0<=Y<12 and (X,Y) not in cells]
                return not(any(rows[Y][X] in 'OPs~R' for X,Y in cells) or any(rows[Y][X] in '#OP' for X,Y in ring) or any(abs(X-q[0])+abs(Y-q[1])<4 for X,Y in cells for q in STARTS) or (x+w>=14 and y+h>=8) or x==1 or y==1)
            can={k:[(x,y,sum(rows[Y][X]=='#' for Y in range(y,y+SIZE[k][1]) for X in range(x,x+SIZE[k][0]))) for x in range(19-SIZE[k][0]) for y in range(11-SIZE[k][1]) if fits(k,x,y)] for k in SIZE}
            for SET in(SETS[a],SETS[a][:3],(1,4,0),(1,4,2),(3,4,0),(3,4,2),(4,4,2),(4,2)):      # не встали четыре - хватит трёх
                need=len(SET)
                for tries in range(6000):
                    p=[]; eaten=0
                    for k in SET:
                        if not can[k]: break
                        x,y,e=can[k][rs.randint(len(can[k]))]; w,h=SIZE[k]
                        if any(x<X+SIZE[K][0]+2 and X<x+w+2 and y<Y+SIZE[K][1]+2 and Y<y+h+2 for K,X,Y in p): break
                        p.append((k,int(x),int(y))); eaten+=e
                    if len(p)<need: continue
                    c=[(x+SIZE[k][0]/2,y+SIZE[k][1]/2) for k,x,y in p]; d=min(np.hypot(c[i][0]-c[j][0],c[i][1]-c[j][1]) for i in range(len(c)) for j in range(i)); score=min(d,7)+eaten*.8+.35*sum(1 for q in c if 3<q[0]<16 and 2.5<q[1]<9)
                    if (best is None or score>best[0]) and not dead(rows,p) and crowd(rows,p)<=178: best=(round(float(score),1),p)
                if best: break
            print(a,m,best); out[-1].append([list(q) for q in best[1]] if best else [])
    s=re.sub(r'\n## Станки цеха.*',"",s,flags=re.S).rstrip()+'\n\n## Станки цеха: [вид, x, y] левой верхней клетки в четверти, дальше зеркально. Ставит art/weight/look/bake.py план, свет под них печёт bake.py свет.\nconst PLANT := '+json.dumps(out).replace(']]], ',']]],\n\t')+'\n'
    open('weight/fields.gd','w',encoding='utf-8').write(s)
CAMP=[(0,9,0),(1,8,11)]                                # то же в weight/descent.gd
def light(job):
    a,m=job; q=10
    if a<0: CW,CH=21,13; z=np.zeros((13,21)); spots=[(k,x,y) for k,x,y in CAMP]; a=1; name='svet_k'; lamps=[(4,4),(10.5,7),(17,4),(5,10),(16.5,9.5)]
    else:
        CW,CH=39,23; s,M=maps(); P=json.loads(s[s.index('const PLANT := ')+15:]); rows=M[a][m]; g=solids(rows,[]); z=(g==1)*.55; name='svet_%d_%d'%(a,m); spots=[]
        for k,x,y in P[a][m]:
            w,h=SIZE[k]; spots+=[(k,X,Y) for X in{x,39-x-w} for Y in{y,23-y-h}]
        rs=np.random.RandomState(a*7+m); lamps=[(x+rs.uniform(-1.2,1.2),y+rs.uniform(-1,1)) for y in(3.5,11.5,19.5) for x in(4,12,19.5,27,35)]
    w_,h=CW*q,CH*q; z=np.kron(z.astype(np.float32),np.ones((q,q),np.float32))
    for k,x,y in spots: sw,sh=SIZE[k]; z[int((y+.06)*q):int((y+sh-.06)*q),int((x+.06)*q):int((x+sw-.06)*q)]=TALL[k]
    gy,gx=np.mgrid[0:h,0:w_].astype(np.float32); warm=[(1,.80,.68),(1,.92,.80),(1,.97,.92),(.90,1,.94),(.90,.96,1)][a]; amb=[(.50,.44,.52),(.50,.46,.48),(.46,.49,.56),(.44,.52,.53),(.46,.53,.62)][a]; L=np.zeros((h,w_,3),np.float32)+np.array(amb)
    src=[(x,y,2.8,.62,4.4,warm) for x,y in lamps]+[(x+1.5,y+3.0,.7,.75,1.7,(1,.46,.18)) for k,x,y in spots if k==0]
    for X,Y,hh,p,Rr,c in src:
        x0,x1,y0,y1=[int(v) for v in(max(0,(X-10)*q),min(w_,(X+10)*q),max(0,(Y-10)*q),min(h,(Y+10)*q))]; gyy,gxx=gy[y0:y1,x0:x1],gx[y0:y1,x0:x1]; zz=z[y0:y1,x0:x1]; k=0
        for s_ in range(6):
            lx=(X+.18*np.cos(s_*1.047))*q; ly=(Y+.18*np.sin(s_*1.047))*q; on=np.ones(gyy.shape,np.float32)
            for t in np.linspace(.03,.97,30): on*=MC(z,[gyy+(ly-gyy)*t,gxx+(lx-gxx)*t],order=1,mode='nearest')<=zz+(hh-zz)*t+.05
            k=k+on/6
        r=np.hypot(gxx-X*q,gyy-Y*q)/q; L[y0:y1,x0:x1]+=(G(k,.7)*p/(1+(r/Rr*1.5)**2)*np.clip(1-(r/9.5)**4,0,1))[...,None]*np.array(c)
    ao=G((z>.05).astype(np.float32),q*.16)*(z<.05); L*=(1-.5*ao)[...,None]; L=np.where(L>.8,.8+(1-np.exp(-(L-.8)/.2))*.2,L)
    save(Image.fromarray((L*255).clip(0,255).astype('u1')),name,90)
if __name__=='__main__':
    job={'листы':(sheets,range(5)),'полы':(floor,range(5)),'свет':(light,[(a,m) for a in range(5) for m in range(3)]+[(-1,0)])}
    if WHAT=='план': plan()
    else:
        with Pool(4) as p: list(p.map(job[WHAT][0],job[WHAT][1]))
