# Боец из деталей. Одна модель на меню и на бой: скин - это замена детали, фигура правится в одном месте (shape).
# fighter.py вид(front|top) детали(через запятую) выход процент [id]
from forge import *
VIEW,PARTS,OUT,PCT=sys.argv[1],sys.argv[2].split(','),sys.argv[3],int(sys.argv[4]); IDS=len(sys.argv)>5 and sys.argv[5]=='id'
LEAN=float(os.environ.get('LEAN',.86)); LEGS=float(os.environ.get('LEGS',.98))
EDGE=steel('edge2',(.36,.31,.285),wear=1.2)
def shape(p):                                       # фигура: уже в поясе, ноги чуть длиннее
    z=p.z; pts=[(0,.95),(1.9,.92),(3.1,.90),(3.75,.86),(4.4,.93),(5.2,1.0)]; w=pts[-1][1]
    for (a,x),(b,y) in zip(pts,pts[1:]):
        if z<=b: w=x+(y-x)*max(0,(z-a)/(b-a)); break
    return V(p.x*w*LEAN,p.y*w*(LEAN+.03),z*LEGS if z<3.2 else 3.2*LEGS+(z-3.2)*.98)
def fit(objs):
    for o,m in objs:
        if m is LINK or o.get('raw'): continue
        bpy.context.view_layer.update(); M=o.matrix_world.copy(); I=M.inverted()
        if o.data.users>1: o.data=o.data.copy()
        for v in o.data.vertices: v.co=I@shape(M@v.co)
def ell(c,r,ax,t0,t1,m,thick=.05,flare=.0,nu=72,nv=12,lip=0):   # чашка-лама вокруг наклонной оси: t - градусы от макушки
    q=V(0,0,1).rotation_difference(ax.normalized())
    def f(u,v):
        a=math.tau*u; t=math.radians(lerp(t0,t1,v)); k=1+flare*v+(lip*max(0,v-.86)/.14); return c+q@V(math.cos(a)*math.sin(t)*r[0]*k,math.sin(a)*math.sin(t)*r[1]*k,math.cos(t)*r[2])
    return sheet(f,nu,nv,m,thick,True)
# ---------- туловище
def torso():
    tube([V(0,.02,2.9),V(0,.02,3.75),V(0,0,4.4),V(0,0,5.0)],[(.80,.52),(.78,.50),(1.0,.60),(1.0,.60)],SKIN)
    tube([V(0,0,3.80),V(0,-.02,4.15),V(0,-.03,4.5),V(0,0,4.92),V(0,.02,5.12)],[(.76,.52),(.84,.60),(.94,.68),(.92,.62),(.52,.44)],IRON,.05,keel=.10)
    for k in range(2): band(4.20-k*.19,3.94-k*.19,(.83-k*.02,.58),(.87-k*.03,.62),IRON,dip=.06,keel=.08)
    # ворот: два кольца, внутри темно
    tube([V(0,-.02,4.98),V(0,-.03,5.26)],[(.66,.60),(.50,.48)],EDGE,.06,nv=6); tube([V(0,.02,5.20),V(0,.02,5.40)],[(.45,.42),(.41,.39)],DARK,.05,nv=5); tube([V(0,.02,5.0),V(0,.02,5.42)],[(.40,.38),(.36,.34)],SKIN,nv=4)
    for a in range(-60,61,30): q=math.radians(a); rivet(V(math.sin(q)*.58,.02-math.cos(q)*.52,5.09),.040)
def skirt():
    for k in range(3): band(3.66-k*.20,3.37-k*.20,(.80+k*.05,.55+k*.03),(.87+k*.055,.61+k*.035),IRON,dip=.05,keel=.05)
    band(3.84,3.62,(.86,.61),(.87,.62),DARK,thick=.07)
    for a in range(-60,61,24):
        if abs(a)>14: q=math.radians(a); rivet(V(math.sin(q)*.91,-math.cos(q)*.665,3.72),.045,BRASS)
    tor(V(0,-.74,3.71),.20,.052,BRASS); ball(V(0,-.72,3.71),.105,BRASS,(1,.7,1))
def cloth():
    def flap(u,v):
        x=(u-.5)*(.56+.16*v)+.03*math.sin(v*4); z=3.48-v*1.78; y=-.72-.14*math.sin(v*2.4)+(.075*math.sin(u*13+v*1.7)+.05*math.sin(u*5+v*5))*min(1,v*1.6)
        if v>.86: z+=.10*abs(math.sin(u*17+.6))*(v-.86)/.14+.07*math.sin(u*41)*(v-.86)/.14
        return V(x,y,z)
    sheet(flap,60,60,RED,.03)
    def seal(u,v): a=math.tau*u; r=lerp(.125,.165,v); p=flap(.5+math.sin(a)*r/.68,(3.48-(2.52+math.cos(a)*r))/1.78); return p+V(0,-.03,0)
    sheet(seal,48,3,BONE,.012,True)
    def dot(u,v): a=math.tau*u; r=lerp(.001,.062,v); p=flap(.5+math.sin(a)*r/.68,(3.48-(2.52+math.cos(a)*r))/1.78); return p+V(0,-.03,0)
    sheet(dot,32,4,BONE,.012,True)
CL=os.environ.get('CLOTH')
if CL: 
    RED=steel('red',tuple(map(float,CL.split(','))),lo=.4,wear=.0,metal=0,rough=.9,tex=.55)
LEATHER=steel('leather',(.150,.075,.036),lo=.5,wear=.55,metal=0,rough=.72,tex=.9); COPPER=steel('copper',(.50,.20,.085),wear=.8,metal=.45); EMBER=bpy.data.materials.new('ember'); EMBER.use_nodes=True; EMBER.node_tree.nodes['Principled BSDF'].inputs['Emission Color'].default_value=(1,.23,.03,1); EMBER.node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value=1.6
FREE|={'leather','copper','ember'}
def turn(o,ax): o.rotation_mode='QUATERNION'; o.rotation_quaternion=V(0,0,1).rotation_difference(ax.normalized()); return o
def tip(at,d,r,h,m): bpy.ops.mesh.primitive_cone_add(radius1=r,radius2=.006,depth=h,location=at+d.normalized()*h*.5,vertices=28); return turn(done(bpy.context.object,m),d)
LATER=[]                                            # цепи строятся после правки фигуры, по уже готовому телу
def links(pts,size): LATER.append((pts,size))
def front(x,z,out=.0): return V(x,-(.70*math.sqrt(max(.02,1-(x/1.06)**2))+.05+out),z)
# ---------- доспехи: каждый - своя вещь из кузни
def cap(q,k=1.0):                                   # котельщик: крышка котла с фланцем
    c=V(q*.96,0,4.66); ax=V(q*.62,-.10,1); d=V(0,0,1).rotation_difference(ax.normalized()); ell(c,(.64,.68,.60),ax,.5,96,IRON,.055); turn(tor(c+d@V(0,0,-.02),.66,.075,EDGE,(0,0,0)),ax)
    for i in range(12): a=math.tau*i/12; ball(c+d@V(math.cos(a)*.60,math.sin(a)*.64,.22),.045,EDGE)
    if q<0:
        t=c+d@V(0,0,.74); turn(tor(t,.24,.042,BRASS,(0,0,0)),ax); turn(cyl(c+d@V(0,0,.66),.06,.22,BRASS,v=16,bev=.0),ax)
        for i in range(3): a=math.tau*i/3; o=box(t+d@V(math.cos(a)*.12,math.sin(a)*.12,0),(.24,.05,.05),BRASS,bev=.012); o.rotation_mode='QUATERNION'; o.rotation_quaternion=d@Quaternion((0,0,1),a)
    else: ball(c+d@V(0,0,.62),.12,BRASS,(1,1,.7))
def boiler():                                       # котёл вместо нагрудника, на груди топка
    tube([V(0,-.02,3.82),V(0,-.03,4.30),V(0,-.03,4.72),V(0,0,4.98),V(0,.02,5.12)],[(.84,.60),(.93,.70),(.93,.69),(.80,.58),(.52,.44)],IRON,.06)
    for z,r in((3.98,(.90,.655)),(4.80,(.93,.68))):
        band(z+.075,z-.075,r,r,EDGE,V(0,-.025,0),thick=.07)
        for a in range(-80,81,20): q=math.radians(a); ball(V(math.sin(q)*(r[0]+.03),-math.cos(q)*(r[1]+.05)-.025,z),.036,EDGE)
    cyl(V(0,-.70,4.39),.25,.10,EMBER,(math.pi/2,0,0),48,0); tor(V(0,-.76,4.39),.29,.062,BRASS)
    for i in range(-2,3): box(V(i*.095,-.80,4.39),(.036,.05,.50-.10*abs(i)),DARK,bev=.01)
def anvil():                                        # молотобоец: наковальня на одном плече, на другом ремни
    q=-1; c=V(q*1.16,-.04,5.30); r=(0,-.20,0); box(c+V(.03,0,-.36),(.74,.62,.36),DARK,r,.06); box(c+V(0,0,-.02),(1.30,.74,.40),IRON,r,.05); tip(c+V(-.60,0,-.10),V(-1,0,-.16),.20,.62,IRON); box(c+V(-.02,0,.20),(1.20,.64,.03),EDGE,r,.01); box(c+V(.36,-.10,.30),(.16,.16,.03),SKIN,r,.0)
    ell(V(q*.94,0,4.60),(.58,.62,.58),V(q*.62,-.10,1),45,96,IRON,.055,.06,lip=.03)
    q=1; ax=V(q*.62,-.10,1); c=V(q*.94,0,4.62)
    for a,b in((18,40),(48,66),(74,90)): ell(c,(.56,.60,.56),ax,a,b,LEATHER,.05)
    ell(c,(.57,.61,.57),ax,.5,15,EDGE,.05)
def coils():                                        # цепник: цепь вокруг плеч и крест на груди
    for q in(-1,1):
        ax=V(q*.72,-.08,1).normalized(); d=V(0,0,1).rotation_difference(ax); c=V(q*.95,0,4.58); ell(c,(.52,.56,.54),ax,.5,95,LEATHER,.05)
        for h,r in((.34,.40),(.13,.56),(-.09,.60)): links([c+d@V(math.cos(a*math.tau/40)*r,math.sin(a*math.tau/40)*r*1.05,h) for a in range(41)],.205)
    for q in(-1,1): links([front(lerp(q*.70,-q*.80,t/24),lerp(5.02,3.86,t/24),.06+(.10 if q>0 else 0)) for t in range(25)],.215)
    tor(V(0,-.96,4.43),.17,.05,EDGE)
def apron():                                        # кочегар: кожаный фартук, медная труба, манометр
    def f(u,v):
        w=lerp(.92,1.42,min(1,v*2.4)) if v<.42 else lerp(1.42,1.62,(v-.42)/.58); x=(u-.5)*w; z=4.80-v*3.02; b=min(1,max(0,(v-.35)/.65)); y=front(x*.92,z,.05).y-.16*b+.055*math.sin(u*15+v*2)*b+.03*math.sin(u*7+1)*b
        if v>.9: z+=.06*math.sin(u*37)*(v-.9)/.1+.05*math.sin(u*11+2)*(v-.9)/.1
        return V(x,y,z)
    sheet(f,60,60,LEATHER,.045); band(3.80,3.62,(.95,.80),(.96,.81),DARK,V(0,-.03,0),thick=.06); tor(V(0,-.90,3.71),.15,.04,BRASS)
    for q in(-1,1): sheet(lambda u,v,q=q:V(lerp(q*.40,q*.52,v)+(u-.5)*.15,lerp(-.78,.10,v**1.6)-.05,4.74+.52*math.sin(v*math.pi/2)*.9),6,14,LEATHER,.045); rivet(f(.5+q*.42,.035)+V(0,-.05,0),.05,BRASS)
    p0=f(.5,.62); sheet(lambda u,v:f(.36+u*.30,.545+v*.12)+V(0,-.045,0),14,8,LEATHER,.03)
    cyl(V(.20,-.83,4.44),.155,.09,BRASS,(math.pi/2,0,0),40,.02); cyl(V(.20,-.88,4.44),.115,.02,BONE,(math.pi/2,0,0),40,0); box(V(.225,-.90,4.47),(.022,.02,.12),SKIN,(0,.7,0),0)
    tube([V(.42,.55,3.7),V(.60,.62,4.7),V(.70,.45,5.22),V(.74,.0,5.40),V(.72,-.42,5.18),V(.60,-.70,4.86),V(.44,-.80,4.62)],[(.075,.075)]*7,COPPER,0,nv=40)
    for z in((V(.69,.30,5.32)),(V(.73,-.22,5.33))): ball(z,.105,BRASS,(1,.7,1))
def rags():                                         # лоскуты вокруг пояса
    for a,l,w in((-62,1.15,.34),(-26,1.75,.36),(8,1.35,.36),(40,1.85,.34),(72,1.0,.32)):
        g=math.radians(a)
        def fl(u,v,g=g,l=l,w=w): z=3.50-v*l; t=g+(u-.5)*w*(1-.35*v); r=1.0+.10*v+.05*math.sin(u*9+v*5+a)*v; z+=(.16*abs(math.sin(u*13+a))*(v-.8)/.2 if v>.8 else 0); return V(math.sin(t)*r*.97,-math.cos(t)*r*.76,z)
        sheet(fl,18,40,RED,.03)
# ---------- наплечник: три ламы, как на портретах
def pauldron(q,hurt=0):
    c=V(q*.94,.0,4.66); ax=V(q*.62,-.10,1)
    if hurt<2:
        ell(c+V(q*.12,0,-.22),(.66,.70,.66),ax,46,98,IRON,.055,.12,lip=.04); ell(c+V(q*.06,0,-.09),(.665,.71,.665),ax,30,79,IRON,.055,.07,lip=.04)
    ell(c+V(0,0,.03),(.68,.73,.68),ax,.5,56,IRON,.055,.0,lip=.05)
    d=V(0,0,1).rotation_difference(ax.normalized())
    for a in (-90+q*20,90+q*20,(180 if q<0 else 0)):
        t=math.radians(47); g=math.radians(a); p=c+d@V(math.cos(g)*math.sin(t)*.69,math.sin(g)*math.sin(t)*.74,.03+math.cos(t)*.69); ball(p,.055,EDGE)
exec(open(HERE+'body.py').read().split('# ---------- ноги')[1].split('# ---------- руки')[0].replace('for q in(-1,1):\n    hip','def leg(q):\n    hip',1)) if 'legs' in PARTS else None
exec('def arm'+open(HERE+'body.py').read().split('def arm')[1].split('\nA=V(')[0])
HELD=[]
if 'legs' in PARTS: leg(-1); leg(1)
if 'torso' in PARTS: torso()
if 'skirt' in PARTS: skirt()
if 'cloth' in PARTS: cloth()
if 'pads' in PARTS: pauldron(-1); pauldron(1)
if 'padl' in PARTS: pauldron(-1)
if 'caps' in PARTS: cap(-1); cap(1)
for n,fn in(('boiler',boiler),('anvil',anvil),('coils',coils),('apron',apron),('rags',rags)):
    if n in PARTS: fn()
IVORY=steel('ivory',(.72,.60,.42),wear=.2,metal=0,rough=.55,tex=.7); FREE.add('ivory'); GREY=steel('grey',(.62,.60,.60),lo=.35,wear=.0,metal=0,rough=.9,tex=.55)
def helm(n):                                        # девять шлемов сверху; смотрят на -y, как и всё тело
    c=V(0,0,0); rx,ry,rz=.60,.66,.64
    def dome(k=1.0,m=IRON): ell(c,(rx*k,ry*k,rz),V(0,0,1),.5,96,m,.05); band(.02,-.16,(rx*k+.02,ry*k+.02),(rx*k+.03,ry*k+.03),EDGE,thick=.05)
    def studs(R=.50,z=.36,k=8): [ball(V(math.sin(math.tau*(i+.5)/k)*R*.93,math.cos(math.tau*(i+.5)/k)*R,z),.038,EDGE) for i in range(k)]
    def slit(w=.62,y=-.62,z=.10): box(V(0,y,z),(w,.07,.09),EMBER,bev=.0)
    if n==0:
        dome(); ridge=tube([V(0,-ry*1.03,.05),V(0,-ry*.78,.48),V(0,0,.70),V(0,ry*.78,.48),V(0,ry*1.03,.05)],[(.075,.075)]*5,EDGE,nv=30); slit()
        for q in(-1,1):
            tube([V(q*.50,.02,.18),V(q*.60,.02,.22)],[(.20,.20),(.17,.17)],EDGE,.03,nv=5); P=[V(q*.55,.02,.20),V(q*.80,.04,.34),V(q*1.00,-.06,.62),V(q*1.08,-.26,.95),V(q*1.02,-.48,1.25)]; tube(P,[(.155,.155),(.135,.135),(.10,.10),(.06,.06),(.008,.008)],IVORY,nv=36)
    if n==1:
        dome(); band(.30,.16,(rx*.93,ry*.93),(rx+.03,ry+.03),BRASS,thick=.06); slit(.46,-.60,.0)
        for i in range(-3,4): x=i*.150; y=-(ry+.16)*math.sqrt(1-(x/.86)**2); tube([V(x*.92,y+.20,.34),V(x,y+.04,.26),V(x,y,.0),V(x*.96,y+.05,-.3)],[(.040,.040)]*4,EDGE,nv=20)
        tube([V(math.sin(a)*.70,-math.cos(a)*(ry+.18),.02) for a in[ -1.0+k*.2 for k in range(11)]],[(.045,.045)]*11,EDGE,nv=40); studs(.44,.44,6)
    if n==2:
        tube([V(0,0,.86),V(0,0,.80),V(0,0,.60),V(0,0,.25),V(0,0,.0),V(0,0,-.12)],[(.06,.06),(.24,.24),(.42,.42),(.52,.52),(.66,.66),(.84,.84)],IRON,.05,nv=60); tor(V(0,0,-.13),.85,.072,BRASS,(0,0,0)); tor(V(0,0,1.02),.19,.055,BRASS,(math.pi/2-.5,0,.35)); tor(V(0,0,.34),.51,.026,EDGE,(0,0,0)); slit(.5,-.70,-.02)
        for i in range(12): a=math.tau*i/12; ball(V(math.cos(a)*.76,math.sin(a)*.76,-.04),.036,EDGE)
    if n==3:
        me=bpy.data.meshes.new('k'); vs=[(0,-.05,1.05),(0,-.92,.05),(.66,-.02,.10),(0,.72,.06),(-.66,-.02,.10),(0,-.80,-.4),(.55,0,-.4),(0,.6,-.4),(-.55,0,-.4)]; fs=[(0,1,2),(0,2,3),(0,3,4),(0,4,1),(1,5,6,2),(2,6,7,3),(3,7,8,4),(4,8,5,1)]; me.from_pydata(vs,[],fs); o=bpy.data.objects.new('k',me); bpy.context.collection.objects.link(o); bpy.context.view_layer.objects.active=o; done(o,IRON,.03)
        for f in o.data.polygons: f.use_smooth=False
        for q in(-1,1): o=box(V(q*.27,-.60,.13),(.52,.05,.06),EMBER,(0,0,q*.86),0)
    if n==4:
        cyl(V(0,0,.05),.58,.72,IRON,bev=.05); tor(V(0,0,.40),.58,.060,EDGE,(0,0,0)); tor(V(0,0,.72),.46,.052,BRASS,(0,0,0)); cyl(V(0,0,.58),.10,.34,BRASS,v=20,bev=.02)
        for i in range(3): a=math.tau*i/3+.5; box(V(math.cos(a)*.23,math.sin(a)*.23,.72),(.46,.075,.06),BRASS,(0,0,a),.02)
        for i in range(12): a=math.tau*i/12; ball(V(math.cos(a)*.53,math.sin(a)*.53,.44),.034,EDGE)
        tube([V(-.44,.36,.3),V(-.50,.44,.62),V(-.62,.56,.74),V(-.74,.66,.74)],[(.075,.075)]*4,EDGE,nv=20)
        for q in(-1,1): tor(V(q*.24,-.60,.12),.13,.045,BRASS); ball(V(q*.24,-.60,.12),.09,EMBER)
    if n==5:
        dome(); slit(.5,-.64,.06)
        for i in range(-3,4):
            a=i*math.radians(27); d=V(math.sin(a),.10,math.cos(a)*.95+.02).normalized(); tip(V(d.x*rx*.92,.04,d.z*rz*.92),d,.145,.60,EDGE)
        for i in range(-2,3):
            a=i*math.radians(36); d=V(math.sin(a)*.8,.62,math.cos(a)*.6+.1).normalized(); tip(V(d.x*rx*.92,d.y*ry*.92,d.z*rz*.92),d,.12,.44,EDGE)
    if n==6:
        cyl(V(0,0,.14),.70,.20,IRON,bev=.04); ell(V(0,0,.12),(.52,.52,.34),V(0,0,1),.5,90,IRON,.04); tor(V(0,0,.36),.30,.075,BRASS,(0,0,0)); ball(V(0,0,.36),.20,DARK,(1,1,.6)); tor(V(0,0,.26),.64,.03,EDGE,(0,0,0))
        for i in range(10): a=math.tau*(i+.5)/10; box(V(math.cos(a)*.76,math.sin(a)*.76,.13),(.40,.25,.17),IRON,(0,0,a),.04)
        for i in range(6): a=math.tau*i/6; ball(V(math.cos(a)*.62,math.sin(a)*.62,.26),.036,EDGE)
        box(V(0,-.62,-.05),(.44,.22,.3),EDGE,bev=.03); slit(.30,-.73,.02)
    if n==7:
        dome(.92,DARK); box(V(-.06,.02,.72),(1.26,.66,.30),IRON,bev=.05); tip(V(.54,.02,.70),V(1,0,.02),.24,.66,IRON); box(V(-.05,.02,.88),(1.14,.56,.03),EDGE,bev=.01); box(V(-.46,.10,.90),(.15,.15,.03),SKIN,bev=0); slit(.5,-.60,.06)
    if n==8:
        dome(); slit(.5,-.64,.06); tube([V(0,.52,.42),V(0,.2,.69),V(0,-.2,.70),V(0,-.62,.34)],[(.070,.060)]*4,BRASS,nv=24); tor(V(0,.60,.46),.14,.048,BRASS,(.6,0,0)); box(V(0,.26,.70),(.60,.11,.10),BRASS,bev=.03)
        P=[V(-.62,-.06,.36),V(-.50,-.38,.42),V(-.26,-.62,.38),V(0,-.70,.32),V(.26,-.62,.38),V(.50,-.38,.42),V(.62,-.06,.36)]; tube(P,[(.045,.045),(.065,.065),(.075,.075),(.085,.085),(.075,.075),(.065,.065),(.045,.045)],BRASS,nv=40)
        for q in(-1,1): tip(V(q*.60,-.10,.38),V(q*.10,1,.05),.13,.26,BRASS)
if VIEW=='top':                                     # каждая деталь отдельным рисунком, свет ровный сверху: в бою его кладёт сама игра
    if PARTS[0]=='arm': arm(1,V(0,.62,4.2),V(0,.05,4.2),V(0,-.62,4.2),V(0,-1.05,4.2),0.0); mid=(0,-.15,4.2)
    elif PARTS[0]=='tail':
        def tl(u,v):
            y=.10+v*1.75; x=(u-.5)*(.74+.42*v)+.04*math.sin(v*5); z=.55-.35*v+(.085*math.sin(u*14+v*2)+.05*math.sin(u*6+v*4))*min(1,.25+v*1.3)
            if v>.80: y-=(.20*abs(math.sin(u*12.6+.5))+.10*abs(math.sin(u*29)))*(v-.80)/.20
            return V(x,y,z)
        sheet(tl,80,80,GREY,.03); mid=(0,.95,0)
    elif PARTS[0].startswith('helm'): helm(int(PARTS[0][4:])); mid=(0,0,0)
    else: mid=(0,0,4.5); fit(made[:]); [chain([shape(x) for x in p],z) for p,z in LATER]
    area((0,0,14),(0,0,0),5.0,1700,(.97,.97,1)); area((-7,7,9),(0,0,0),5,420,(.92,.94,1)); area((7,-7,9),(0,0,0),5,420,(1,.95,.92))
    shoot(OUT,PCT,IDS,90,mid,3.2,3.2,.75)
if VIEW=='front':
    A=V(-1.36,-.42,2.62); B=V(1.00,-1.02,3.16)
    if 'arms' in PARTS:
        arm(-1,V(-1.02,0,4.75),V(-1.24,.12,3.86),V(-1.35,-.26,3.02),V(-1.38,-.44,2.5),0.18)
        arm(1,V(1.02,0,4.75),V(1.34,.10,3.92),V(1.20,-.66,3.36),V(1.00,-1.10,3.10),-0.30)
    fit(made[:])
    for p,z in LATER: chain([shape(x) for x in p],z)
    if 'chain' in PARTS:
        S0,S1=shape(V(-1.44,-.46,1.94)),shape(V(-1.44,-.46,2.55)); a,b=shape(A+V(.08,-.12,-.14)),shape(B+V(-.16,-.10,-.12)); c=shape(B+V(.12,-.08,-.18)); R=V(1.50*LEAN+.08,-1.40,1.02)
        chain([S0,S1],.215); chain(sag(a,b,1.05),.215); chain(sag(c,R,.10,12),.215)
    o=ball(shape(V(0,.05,5.75)),1,DARK,(.50,.50,.6)); o.visible_camera=False; made.pop()
    area((-6.2,-5.5,9.0),(0,0,2.6),2.0,2450,(.96,.95,1)); area((5.2,5.4,5.0),(0,0,3.2),1.5,900,(1,.27,.035)); area((4.4,5.0,.8),(0,0,1.4),1.5,420,(1,.25,.03)); area((1.5,-9,2.0),(0,0,2.6),7,55,(.9,.85,.9))
    shoot(OUT,PCT,IDS,9,(0,0,(2.95-.35)/math.cos(math.radians(9))),4.4,6.0)
