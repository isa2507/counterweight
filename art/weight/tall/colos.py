# colos.py часть папка процент : железный великан в полный рост, 16 сторон. 1 единица = 0.43 клетки. Детали те же, что у вида сверху (epic.py)
import sys, os
HERE=os.path.dirname(os.path.abspath(__file__))+'/'; A_=sys.argv[1:]; WHAT_,OUTD,PC=A_[0],A_[1].rstrip('/')+'/',int(A_[2]); ONLY=A_[3].split(',') if len(A_)>3 and A_[3] else None; DIRS=[int(x) for x in A_[4].split(',')] if len(A_)>4 else range(16)
os.makedirs(OUTD,exist_ok=True); __file__=HERE+'forge.py'; exec(compile(open(HERE+'forge.py').read(),'forge','exec'))
exec(compile(open(HERE+'kit.py').read().replace('from forge import *','').split('globals()[WHAT]()')[0],'kit','exec'))
exec(compile(open(HERE+'epic.py').read().split('globals()[WHAT]()')[0],'epic','exec'))
import json, time
PIT=60.0; TH=math.radians(PIT); ZM=4.6; WIDE=13.0; D=40; NEAR=9.0; X90=(math.pi/2,0,0)
def clear():
    global base
    for o in list(bpy.data.objects):
        if o.type in('MESH','EMPTY'): bpy.data.objects.remove(o)
    made.clear(); base=None
def boot(x,y,z):
    f=V(x,y,z); o=prism([(-.72,.95),(.72,.95),(.82,-.60),(.50,-1.30),(-.50,-1.30),(-.82,-.60)],0,.62,IRON,.86,bev=.09); o.location+=f
    for i in range(3): box(f+V(0,-.95+i*.36,.62),(1.02-i*.02,.16,.10),EDGE,bev=.02)
    for q in(-1,1): ball(f+V(q*.80,.2,.32),.09,EDGE)
def leg_(q,foot,hip=V(0,0,0)):
    h=V(q*1.0,.05,4.0)+hip; a=V(*foot)+V(0,.30,.62); k=(h+a)/2+V(q*.12,-.55-max(0,foot[2])*.25,.15)
    boot(*foot); ball(a+V(0,0,.05),.48,DARK); tube([a,a.lerp(k,.35),a.lerp(k,.8),k],[(.46,.50),(.66,.72),(.70,.74),(.52,.56)],IRON,nv=24); tube([k,k.lerp(h,.3),k.lerp(h,.8),h],[(.56,.60),(.72,.76),(.80,.84),(.70,.74)],IRON,nv=24)
    c=cyl(k+V(0,-.12,0),.50,1.36,DARK,(0,math.pi/2,0),bev=.05,v=40); tor(k+V(q*.70,-.12,0),.40,.09,EDGE,(0,math.pi/2,0)); ball(k+V(q*.72,-.12,0),.18,BRASS); box(k+V(0,-.66,.05),(.86,.22,.80),IRON,(.15,0,0),.10); ball(k+V(0,-.80,.05),.13,EDGE)
    for q2 in(-1,1): tube([a+V(q2*.34,-.42,.1),k+V(q2*.34,-.42,-.35)],[(.09,.09)]*2,BRASS,nv=8)
FEET=dict(stand=((-1.25,-.35,0),(1.25,.25,0)),stepL=((-1.2,-1.35,0),(1.2,1.05,.22)),stepR=((-1.2,1.05,.22),(1.2,-1.35,0)),stomp=((-1.3,.25,0),(1.25,-1.15,2.1)))
def legs(n):
    leg_(-1,FEET[n][0]); leg_(1,FEET[n][1]); tube([V(0,.02,3.45),V(0,.02,3.8),V(0,.02,4.35)],[(1.05,.85),(1.45,1.10),(1.40,1.05)],DARK,nv=16); box(V(0,-1.05,3.75),(.86,.22,1.15),IRON,(.10,0,0),.08); box(V(0,-1.19,3.75),(.16,.10,.95),EDGE,(.10,0,0),.02)
def torso(torn=False):
    tube([V(0,0,4.0),V(0,0,4.7),V(0,0,5.8),V(0,0,7.0),V(0,0,7.9),V(0,0,8.2)],[(1.35,1.05),(1.72,1.32),(2.02,1.58),(2.05,1.58),(1.55,1.22),(1.0,.85)],IRON,.06,nv=60)
    for z,rx,ry in((4.55,1.70,1.32),(6.05,2.08,1.63),(7.45,1.92,1.50)):
        tor(V(0,0,z),1,.06,EDGE,(0,0,0),(rx,ry,1.8))
        for i in range(18): a=math.tau*i/18; ball(V(math.cos(a)*rx*1.02,math.sin(a)*ry*1.02,z+.30),.075,EDGE)
    # грудь: щит с ребром и решётка
    box(V(0,-1.52,6.75),(2.30,.34,1.35),IRON,(-.10,0,0),.12); box(V(0,-1.74,6.75),(.20,.14,1.30),EDGE,(-.10,0,0),.03); [ball(V(q*.95,-1.74,6.75+z),.09,EDGE) for q in(-1,1) for z in(-.45,0,.45)]
    box(V(0,-1.50,5.25),(1.70,.20,.86),DARK,(.14,0,0),.05); [box(V(0,-1.63+.03*i,4.98+i*.26),(1.60,.12,.10),EDGE,(.14,0,0),.02) for i in range(3)]
    # топка на спине: в неё и надо бить
    cyl(V(0,1.55,6.15),1.22,.62,IRON,X90,bev=.07); tor(V(0,1.88,6.15),1.10,.13,EDGE); cyl(V(0,1.84,6.15),.96,.08,EMBER_,X90,bev=0)
    for i in range(-2,3): box(V(i*.34,1.92,6.15),(.12,.10,1.90*math.sqrt(max(.05,1-(i*.34/1.0)**2))),DARK,bev=.02)
    box(V(0,1.93,6.15),(1.90,.10,.14),DARK,bev=.02); [ball(V(math.cos(math.tau*i/14)*1.12,1.98,6.15+math.sin(math.tau*i/14)*1.12),.075,EDGE) for i in range(14)]
    # плечи
    for q in(-1,1):
        if torn and q>0:
            cyl(V(2.45,0,7.2),.95,1.3,DARK,X90,bev=.06); o=gear(V(0,0,0),.95,14,EDGE,.22,5,BRASS); [setattr(x,'location',V(2.5,-.75,7.35)+x.location) for x,_ in made[-1:]]
            tor(V(2.45,-.70,7.2),.72,.12,BRASS); tor(V(2.45,.70,7.2),.72,.12,EDGE); tube([V(1.5,-.8,7.9),V(2.1,-1.0,8.2),V(2.9,-.6,8.0)],[(.12,.12)]*3,COPPER,nv=20); tube([V(1.6,.7,7.8),V(2.3,.9,8.1),V(3.0,.5,7.7)],[(.10,.10)]*3,COPPER,nv=20)
        else:
            barrel(V(q*2.55,-1.05,7.2),V(q*2.55,1.05,7.2),.98,IRON,EDGE,3); cyl(V(q*2.55,0,8.18),.36,.20,EDGE,bev=.04,v=8); ball(V(q*2.55,0,8.30),.16,BRASS); [ball(V(q*2.55,e*1.28,7.2),.22,BRASS) for e in(-1,1)]
        # трубы
        c=V(q*1.02,.95,8.55); cyl(c,.42,1.70,IRON,bev=.04,v=40); tor(c+V(0,0,.84),.41,.10,EDGE,(0,0,0)); tor(c+V(0,0,.2),.42,.06,EDGE,(0,0,0)); cyl(c+V(0,0,.86),.32,.05,TAR,bev=0,v=40)
        tube([V(q*.85,1.7,6.9),V(q*1.35,1.85,7.4),V(q*1.75,1.35,7.7),V(q*1.8,.6,7.75)],[(.12,.12)]*4,COPPER,nv=30)
    tor(V(0,-.25,8.12),.92,.15,EDGE,(0,0,0))
def head_():
    n=len(made); gi_head(); g=V(0,-.55,8.55); R=Matrix.Rotation(.26,4,'X'); bpy.context.view_layer.update()
    for o,_ in made[n:]: o.matrix_world=Matrix.Translation(g)@R@Matrix.Scale(1.18,4)@o.matrix_world
def fist():                                          # кулак-молот с наручем; штоки к плечу рисует игра
    prism([(-.92,.10),(.92,.10),(1.04,-.62),(.86,-1.22),(-.86,-1.22),(-1.04,-.62)],-.72,.72,IRON,.90,(0,-.6),.12)
    for i in range(4): x=-.72+i*.48; box(V(x,-1.12,.02),(.42,.50,1.18),IRON,bev=.12); ball(V(x,-1.02,.70),.10,EDGE)
    tube([V(0,1.25,0),V(0,.8,0),V(0,.1,0)],[(.62,.62),(.78,.78),(.72,.72)],IRON,nv=20); tor(V(0,1.18,0),.64,.11,EDGE); tor(V(0,.45,0),.76,.08,EDGE); cyl(V(0,1.22,0),.50,.10,TAR,X90,bev=0)
    tube([V(.98,-.30,.1),V(1.16,-.75,.3),V(.80,-1.20,.62)],[(.23,.23),(.24,.24),(.18,.18)],IRON,nv=20)
JOBS=dict(glegs={n:(lambda n=n:legs(n)) for n in FEET},gbody={'0':lambda:torso(),'1':lambda:torso(True)},ghead={'0':head_},gfist={'0':fist})[WHAT_]
CAST=[]
exec(compile(open(HERE+'tall.py').read().split('# ---------- съёмка')[1].replace('\ncasters()','').replace('    casters(); ','    '),'film','exec'))
