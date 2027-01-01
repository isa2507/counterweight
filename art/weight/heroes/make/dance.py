# dance.py кто выход танец [кадры…] : снимает танец покадрово. Модель та же, что в model.py, поверх неё скелет:
# таз, корпус, голова, руки с локтями, стопы. Кадры -> *_c _d _i _s, дальше печать ink.py (см. dance.sh)
import sys,os,math,json
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
WHO,OUT,KIND=sys.argv[1:4]; WANT=[int(a) for a in sys.argv[4:]]
from moves import MOVES,FRAMES
S=lambda a,b,x:(lambda t:t*t*(3-2*t))(max(0,min(1,(x-a)/(b-a))))
src=open(HERE+'/model.py').read()
def sub(a,b,n=1):
    global src
    assert src.count(a)>=1,a; src=src.replace(a,b,n)
sub("left,right=POSE[os.environ.get('POSE','stoit')]","left,right=ARMS")
sub("TORSO[0]=True; M2=m","TORSO[0]=2; M2=m")
sub("    step=dict(beg1=","    step=0.06; return legs_(m,boot,step,r)\n    step=dict(beg1=")
sub("def trunk(","def legs_(m,boot,step,r):\n    for q in(-1,1): cyl((q*.27,0,.80),(q*.34,0,.28),r,m,r*.95); ball((q*.36,-.10,.17),.235,boot,(.92,1.32,.66)); cyl((q*.36,-.02,.20),(q*.34,0,.46),.20,boot,.215)\ndef trunk(")
sub("q=V((h.x,h.y-.17,h.z+2.02))","q=V((h.x,h.y-.17,h.z+2.02)); H_=1")
sub("                z=p.z; k=lerp","                H_=0; z=p.z; k=lerp")
sub("*.12; v.co=q","*.12; v.co=RIG(q,int(o.get('b',0)),H_)")
cut=src.index("root=bpy.data.objects.new('root'"); BUILD=src[:cut]; SHOOT=src[cut:src.index("BASE=OUT; SPP=")]
import bpy
from mathutils import Vector as V, Matrix, Euler
def limb(q,a):                                       # плечо и предплечье углами: вбок-вперёд (0 вбок, 90 вперёд, 180 поперёк) и вверх
    d=lambda az,el:V((q*math.cos(math.radians(az))*math.cos(math.radians(el)),-math.sin(math.radians(az))*math.cos(math.radians(el)),math.sin(math.radians(el))))
    s=V((q*.56,0,1.30)); e=s+d(*a[:2])*.52; return tuple(e),tuple(e+d(*a[2:])*.64)
def rig(P):
    hip=V(P.get('hip',(0,0,0))); tor_=Euler([math.radians(x) for x in P.get('body',(0,0,0))],'YXZ').to_matrix(); hd=Euler([math.radians(x) for x in P.get('head',(0,0,0))],'YXZ').to_matrix()
    fl,fr=V(P.get('fl',(0,0,0))),V(P.get('fr',(0,0,0))); kn=P.get('knee',0); piv=V((0,0,1.10)); neck=V((0,-.12,1.72))
    full=math.radians
    def f(q,b,h):
        if h: q=neck+hd@(q-neck); w=u=1
        elif b==2: w=u=1                             # рука целиком едет с корпусом
        else: w=S(.95,1.55,q.z); u=S(.42,1.10,q.z)
        side=S(-.16,.16,q.x); foot=fl.lerp(fr,side); bulge=4*u*(1-u)
        if w>=1: r=tor_@(q-piv)+piv
        elif w>0: e=Matrix.Identity(3).lerp(tor_,w); r=e@(q-piv)+piv
        else: r=q.copy()
        near=S(.05,.42,abs(q.x))
        if q.y<-.38 and q.z>.30: foot=foot*S(.24,.46,abs(q.x))      # лента на поясе висит сама, за ногой не тянется
        r+=hip*u+foot*(1-u); r.x+=kn*bulge*.9*(1 if q.x>0 else -1)*near; r.y-=kn*bulge*.5
        return r
    return f
n=FRAMES[KIND]
for k in (WANT or range(n)):
    out='%s_%02d'%(OUT,k)
    if os.path.exists(out+'.png') : continue
    P=MOVES[KIND](k/n); sys.argv=['model.py',WHO,out,'6']; g={'__name__':'m','ARMS':(limb(-1,P['al']),limb(1,P['ar'])),'RIG':rig(P)}
    exec(compile(BUILD,'model','exec'),g); exec(compile(SHOOT,'shoot','exec'),g)
    root,l,go,clay,dm=[g[x] for x in('root','l','go','clay','dm')]; root.rotation_euler=(0,0,math.radians(P.get('turn',0)+P.get('face',0)))
    g['OUT']=out; spp=int(os.environ.get('SPP','6'))
    go('_c.png',clay,spp,True,'Standard'); l.use_shadow=True; go('_s.png',clay,spp,True,'Standard'); l.use_shadow=False; go('_d.png',dm,1,False,'Raw'); go('_i.png',None,1,False,'Raw'); json.dump(g['names'],open(out+'.json','w'))
