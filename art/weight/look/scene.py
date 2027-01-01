# scene.py выход : проба вида «живой цех», станки одной сценой. Запуск из /opt/bl/v/bin/python. В игру не входит.
# 1 клетка арены = 2 единицы. Кадр: клетки 16..34 на 9..20. Помощники и съёмка взяты из heroes/make/model.py.
import sys, os, math, random
OUT=os.path.abspath(sys.argv[1]); HERE=os.path.dirname(os.path.abspath(__file__))
src=open(HERE+'/../heroes/make/model.py',encoding='utf-8').read().split('\n')
cut=lambda a:next(i for i,s in enumerate(src) if s.startswith(a))
SHEET=os.environ.get('SHEET')=='1'      # 1: лист станков для игры, иначе показной цех
PX=int(os.environ.get('PX','220')); CW,CH=(12,9) if SHEET else (18,11); MX,MY=(6,4.5) if SHEET else (25,14.5)
os.environ.update(W=str(CW*2),EL='82',ZM='0',SPP=os.environ.get('SPP','12'),RES='64')
sys.argv=['x','x',OUT,'6']
exec('\n'.join(src[:cut('# ---- общее')]))
random.seed(7)
def P(x,y,z=0): return V(((x-MX)*2,-(y-MY)*2,z))
def at(c,x,y,z): return c+V((x,y,z))
def bolts(c,w,h,z,nx,ny,r=.09,m='brass'):
    for i in range(nx):
        for s in(-1,1): ball(at(c,(i/(nx-1)-.5)*w,s*h/2,z),r,m,(1,1,.6))
    for j in range(1,ny-1):
        for s in(-1,1): ball(at(c,s*w/2,(j/(ny-1)-.5)*h,z),r,m,(1,1,.6))
def wheel(c,R,m,sp=6,ph=0,r=.09):
    tor(c,R,r,m)
    for i in range(sp): a=ph+i*math.tau/sp; cyl(c,at(c,math.cos(a)*R,math.sin(a)*R,0),r*.7,m)
    ball(c,r*2.2,m)
def cog(c,R,T,m,hub,ph=0,h=.34):
    lathe([(R*.70,0),(R,0),(R,h),(R*.70,h),(R*.70,0)],m,at=c)
    for i in range(T): a=ph+i*math.tau/T; box(at(c,math.cos(a)*(R+.12),math.sin(a)*(R+.12),h/2),(.36,math.tau*R/T*.50,h*.96),m,(0,0,a),.05)
    for i in range(6): a=ph+i*math.tau/6; box(at(c,math.cos(a)*R*.42,math.sin(a)*R*.42,h*.45),(R*.66,.26,h*.6),m,(0,0,a),.05)
    cyl(at(c,0,0,-.1),at(c,0,0,h+.25),R*.22,hub); cyl(at(c,0,0,h+.25),at(c,0,0,h+.33),R*.10,'dark')
def gauge(c,r=.34): cyl(c,at(c,0,0,.16),r,'brass'); cyl(at(c,0,0,.16),at(c,0,0,.19),r*.78,'dial'); box(at(c,r*.2,r*.2,.22),(r*.8,.06,.04),'heat',(0,0,.8),.01)
def furnace(c):                                    # печь: кирпичный свод в стяжках, труба, пасть вниз
    box(at(c,0,0,.25),(6.4,4.4,.5),'cast',bev=.14); bolts(c,6.0,4.0,.52,8,6)
    lathe([(0,2.05),(.9,1.98),(1.7,1.72),(2.25,1.2),(2.45,.5),(2.45,.3)],'brick',(1.12,.76),at(c,0,.15,0))
    for x in(-1.55,0,1.55): 
        k=(1-(x/2.75)**2)**.5; tube([at(c,x,.15+1.92*k*math.cos(t),.35+1.78*k*math.sin(t)) for t in [i*math.pi/10 for i in range(11)]],.13,'cast')
    q=at(c,-1.9,.95,0); cyl(at(q,0,0,.4),at(q,0,0,2.5),.72,'cast',.66); tor(at(q,0,0,2.5),.66,.13,'copper'); cyl(at(q,0,0,2.45),at(q,0,0,2.52),.56,'dark')
    box(at(c,0,-2.05,.85),(3.5,1.1,1.1),'cast',bev=.12); box(at(c,0,-2.0,1.42),(2.9,.46,.12),'copper',bev=.04); bolts(at(c,0,-2.0,0),2.6,.01,1.5,5,2,.07)
    box(at(c,0,-2.95,.22),(3.1,.95,.34),'cast',bev=.06); box(at(c,0,-2.90,.40),(2.66,.66,.10),'glow',bev=.02)
    for i in range(15): ball(at(c,random.uniform(-1.2,1.2),random.uniform(-3.14,-2.66),.46),random.uniform(.10,.19),random.choice(['ember','ember','dark']),(1,1,.7),(0,0,i))
    for s in(-1,1): box(at(c,s*1.82,-2.85,.55),(.24,1.3,.9),'copper',(0,0,s*.35),.06)
    gauge(at(c,2.45,-1.55,.5)); 
def belt(a,b,w=1.9):                               # лента: рама, ролики, пластины
    L=b.x-a.x; m=(a+b)/2
    box(at(m,0,0,.06),(L,w-.3,.12),'dark',bev=.02)
    n=int(L/.62)
    for i in range(n): box(at(a,(i+.5)*L/n,0,.15),(L/n*.84,w-.42,.10),'plank',bev=.03)
    for s in(-1,1): box(at(m,0,s*(w/2-.10),.20),(L,.20,.34),'cast',bev=.04)
    for i in range(int(L/1.5)):
        for s in(-1,1): ball(at(a,(i+.5)*1.5,s*(w/2-.10),.38),.07,'brass')
def ingot(c,m='glow'): box(at(c,0,0,.36),(.92,.52,.34),m,(0,0,random.uniform(-.1,.1)),.09)
def press(c):                                      # паровой молот: рама на двух ногах, цилиндр, горячая наковальня
    box(at(c,0,0,.25),(5.0,5.2,.5),'cast',bev=.14); bolts(c,4.6,4.8,.52,6,7)
    for s in(-1,1): box(at(c,s*1.75,0,1.1),(.95,3.5,1.5),'paint',bev=.16); bolts(at(c,s*1.75,0,0),.6,2.9,1.87,2,5,.08)
    box(at(c,0,.55,2.0),(4.2,1.7,.5),'paint',bev=.14); box(at(c,0,.55,2.28),(3.5,1.0,.10),'cast',bev=.04)
    lathe([(0,3.0),(.35,3.0),(.45,2.92),(.95,2.86),(1.05,2.72),(1.05,2.0)],'copper',at=at(c,0,.55,0)); tor(at(c,0,.55,2.72),1.06,.11,'brass'); cyl(at(c,0,.55,2.95),at(c,0,.55,3.08),.28,'cast')
    for i in range(8): a=i*math.tau/8; ball(at(c,.72*math.cos(a),.55+.72*math.sin(a),2.93),.085,'brass')
    box(at(c,0,-1.45,.72),(1.9,1.5,.5),'steel_',bev=.10); box(at(c,0,-1.45,1.05),(1.0,.62,.22),'glow',bev=.07)
    tube([at(c,.9,.8,2.5),at(c,1.9,1.3,2.5),at(c,2.0,2.3,1.5),at(c,2.0,2.55,.4)],.20,'copper'); wheel(at(c,-1.75,-1.15,2.1),.50,'valve',5,.3)
def engine(c):                                     # паровая машина: котёл в обручах, шатун, большая шестерня
    box(at(c,0,0,.22),(8.4,4.5,.44),'cast',bev=.14); bolts(c,8.0,4.1,.46,10,6)
    cyl(at(c,-3.7,.75,1.1),at(c,.1,.75,1.1),.98,'paint',n=56); ball(at(c,-3.7,.75,1.1),.96,'paint',(.45,1,1)); ball(at(c,.1,.75,1.1),.96,'paint',(.45,1,1))
    for x in(-3.3,-2.1,-.9,-.1): tor(at(c,x,.75,1.1),.99,.085,'brass',(0,math.pi/2,0))
    cyl(at(c,-2.7,.75,1.9),at(c,-2.7,.75,2.5),.34,'copper',.30); tor(at(c,-2.7,.75,2.5),.30,.08,'brass'); cyl(at(c,-2.7,.75,2.5),at(c,-2.7,.75,2.54),.2,'dark'); wheel(at(c,-1.5,.75,2.3),.42,'valve',5)
    cyl(at(c,2.35,.05,.44),at(c,2.35,.05,.60),.5,'dark') if SHEET else cog(at(c,2.35,.05,.55),1.62,16,'steel_','copper',.08); cog(at(c,.25,-1.35,.55),.62,7,'copper','cast',.2)
    box(at(c,-2.3,-1.35,.85),(2.2,.95,.8),'cast',bev=.12); cyl(at(c,-1.2,-1.35,.95),at(c,.25,-1.35,1.05),.13,'steel_'); bolts(at(c,-2.3,-1.35,0),1.8,.6,1.28,4,2,.07); gauge(at(c,-3.75,-1.5,.44),.36)
def crate(c,a=0,k=.92,z=0):                        # дощатый ящик в железных углах
    R=lambda x,y:at(c,x*math.cos(a)-y*math.sin(a),x*math.sin(a)+y*math.cos(a),z); s=2*k
    box(R(0,0)+V((0,0,.6)),(s*.93,s*.93,1.2),'dark',(0,0,a),.03)
    for i in range(5): box(R(0,(i-2)*s*.184)+V((0,0,1.22)),(s*.92,s*.168,.10),'plank' if i%2 else 'plank2',(0,0,a),.03)
    box(R(0,0)+V((0,0,1.33)),(s*1.14,.24,.10),'plank2',(0,0,a+math.pi/4),.03)
    for q in(-1,1):
        box(R(0,q*s*.45)+V((0,0,1.35)),(s,.22,.14),'cast',(0,0,a),.03); box(R(q*s*.45,0)+V((0,0,1.35)),(.22,s,.14),'cast',(0,0,a),.03)
        for w in(-1,1): ball(R(q*s*.45,w*s*.45)+V((0,0,1.43)),.09,'brass')
def barrel(c,r=.86,m='paint'):
    cyl(c,at(c,0,0,1.3),r,m,r*.97); tor(at(c,0,0,.9),r,.06,'cast'); cyl(at(c,0,0,1.3),at(c,0,0,1.34),r*.9,m); tor(at(c,0,0,1.5),r*.91,.06,'cast'); cyl(at(c,r*.4,r*.25,1.36),at(c,r*.4,r*.25,1.5),.15,'brass'); box(at(c,-.1,-.1,1.40),(r*1.3,.16,.05),'cast',(0,0,.6),.02)
def vent(c):                                       # паровой клапан: толстая рама, косые метки, решётка над горячим
    box(at(c,0,0,.05),(1.96,1.96,.10),'cast',bev=.05); box(at(c,0,0,.10),(1.44,1.44,.06),'hotpit',bev=.0)
    for i in range(6): box(at(c,0,(i-2.5)*.235,.17),(1.46,.10,.10),'steel_',bev=.02)
    for s in(-1,1):
        box(at(c,0,s*.84,.14),(1.96,.26,.10),'warn',bev=.03); box(at(c,s*.84,0,.14),(.26,1.5,.10),'warn',bev=.03)
        for i in range(5): box(at(c,(i-2)*.38,s*.84,.20),(.16,.34,.03),'dark',(0,0,-.6),0); box(at(c,s*.84,(i-2)*.38,.20),(.34,.16,.03),'dark',(0,0,-.6),0)
def pipe(pts,r=.19,m='copper'):
    pts=[V(p) for p in pts]
    for a,b in zip(pts,pts[1:]):
        cyl(a,b,r,m); n=max(1,int((b-a).length/2.2)); d=(b-a).normalized(); rot=V((0,0,1)).rotation_difference(d).to_euler()
        for i in range(1,n+1): q=a.lerp(b,(i-.5)/n); cyl(q-d*.12,q+d*.12,r*1.45,'cast')
    for p in pts[1:-1]: ball(p,r*1.35,'cast')
def cargo(c):                                      # груз: два рифлёных контейнера и бочка на поддоне
    box(at(c,0,0,.1),(5.8,3.8,.2),'plank2',bev=.04)
    for y,m,x,w in((.95,'paint',-.0,5.5),(-.95,'rustb',-.85,3.8)):
        box(at(c,x,y,.95),(w,1.74,1.6),m,bev=.06)
        for i in range(int(w/.42)): box(at(c,x-w/2+.3+i*(w-.6)/(int(w/.42)-1),y,1.78),(.17,1.5,.10),m,bev=.03)
        for q in(-1,1): box(at(c,x+q*(w/2-.08),y,1.80),(.2,1.8,.16),'cast',bev=.03)
    barrel(at(c,1.95,-.95,.2),.80,'copper')
def pump(c):                                       # насос: бак в обручах, вентиль, датчик
    box(at(c,0,0,.18),(3.9,1.9,.36),'cast',bev=.10); bolts(c,3.6,1.6,.38,5,2,.08)
    cyl(at(c,-1.25,0,.95),at(c,.85,0,.95),.72,'paint',n=56); ball(at(c,-1.25,0,.95),.70,'paint',(.45,1,1)); ball(at(c,.85,0,.95),.70,'paint',(.45,1,1))
    for x in(-1.0,-.2,.6): tor(at(c,x,0,.95),.73,.07,'brass',(0,math.pi/2,0))
    wheel(at(c,-.6,0,1.9),.42,'valve',5); gauge(at(c,1.55,.45,.36),.30); tube([at(c,.9,0,1.5),at(c,1.5,-.1,1.5),at(c,1.55,-.55,1.0),at(c,1.55,-.6,.3)],.15,'copper')
def warnframe(c):
    for s in(-1,1):
        box(at(c,0,s*.86,.14),(1.96,.24,.10),'warn',bev=.03); box(at(c,s*.86,0,.14),(.24,1.5,.10),'warn',bev=.03)
        for i in range(5): box(at(c,(i-2)*.38,s*.86,.20),(.16,.24,.03),'dark',(0,0,-.6),0); box(at(c,s*.86,(i-2)*.38,.20),(.24,.16,.03),'dark',(0,0,-.6),0)
def safe(c):                                       # кованый ящик: сплошное железо, латунный замок
    box(at(c,0,0,.6),(1.84,1.84,1.2),'cast',bev=.10); box(at(c,0,0,1.24),(1.3,1.3,.12),'steel_',bev=.05); bolts(c,1.6,1.6,1.24,3,3,.10)
    box(at(c,0,0,1.38),(.62,.50,.16),'brass',bev=.06); box(at(c,0,-.04,1.48),(.12,.24,.03),'dark',bev=.0)
if SHEET:                                          # место на листе в клетках, середина вещи; те же числа в weight/plant.gd
    furnace(P(1.85,1.60)); engine(P(5.95,1.45)); cargo(P(10.2,1.3)); press(P(1.85,5.0)); pump(P(4.9,4.1))
    cog(P(7.5,4.3,.55),1.62,16,'steel_','copper',.08); crate(P(9.5,3.6)); crate(P(11.0,3.6),math.pi/2); barrel(P(9.5,5.1)); safe(P(11.0,5.1)); warnframe(P(4.4,6.0))
else:
    furnace(P(19,11.0)); belt(P(20.75,10.9),P(28.75,10.9)); press(P(30.3,11.25)); engine(P(19.35,17.45))
    for x in(21.6,23.3,25.1,26.9): ingot(P(x,10.9),'glow' if x<24 else 'ember')
    vent(P(25.5,16.5)); vent(P(22.5,13.5)); vent(P(32.5,14.5))
    pipe([P(20.9,18.3,.66),P(21.9,18.3,.2),P(21.9,17.9,.2),P(25.5,17.9,.2),P(25.5,17.05,.2)]); pipe([P(20.3,11.9,.66),P(20.95,11.9,.2),P(20.95,13.5,.2),P(21.95,13.5,.2)]); pipe([P(31.3,12.2,.66),P(31.9,12.4,.2),P(32.5,12.4,.2),P(32.5,13.95,.2)])
    crate(P(28.5,15.5)); crate(P(28.5,16.5),math.pi/2); crate(P(29.5,16.5)); crate(P(16.9,14.5)); crate(P(23.5,18.9),math.pi/2); barrel(P(31.5,17.5)); barrel(P(32.5,17.55),.84,'rustb'); barrel(P(32.0,18.45),.84)
    barrel(P(24.5,12.5),.84,'rustb'); crate(P(33.3,10.5)); crate(P(27.5,18.9))
WHO='scene'; FAM='scene'
tail='\n'.join(src[cut('root=bpy'):]).replace("r.resolution_x=r.resolution_y=int(os.environ.get('RES','704'))","r.resolution_x=CW*PX; r.resolution_y=CH*PX")
exec(tail)
