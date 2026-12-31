# Вещи пяти арен, строго сверху. Клетка поля = 2 единицы. kit.py вещь выход процент [id]
from forge import *
WHAT,OUT,PCT=sys.argv[1],sys.argv[2],int(sys.argv[3]); IDS=len(sys.argv)>4 and sys.argv[4]=='id'
random.seed(sum(map(ord,WHAT)))
def worn(m,col):                                    # чем светлеют стёртые кромки
    for n in m.node_tree.nodes:
        if n.type=='MIX' and tuple(round(x,2) for x in n.inputs[7].default_value)[:3]==(.86,.70,.55): n.inputs[7].default_value=(*col,1)
    return m
def glow(name,c,e): m=bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(0,0,0,1); b.inputs['Emission Color'].default_value=(*c,1); b.inputs['Emission Strength'].default_value=e; return m
PLATE=steel('plate',(.215,.195,.200)) if not WHAT.startswith('gor') else steel('plate',(.135,.110,.108)); EDGE=steel('edge',(.36,.31,.285),wear=1.2); DEEP=steel('deep',(.085,.076,.080),wear=.5); COPPER=steel('copper',(.46,.185,.080),wear=.9,metal=.45); COPPER2=steel('copper2',(.33,.135,.070),wear=.8,metal=.4); PATINA=steel('patina',(.13,.21,.185),wear=.7,metal=.2,rough=.7)
def wood(n,c,k=3): return [steel('%s%d'%(n,i),tuple(x*(.84+.16*i) for x in c),wear=.45,metal=0,rough=.8,tex=.95) for i in range(k)]
PINE=wood('pine',(.235,.135,.072)); TEAL=wood('teal',(.105,.135,.125)); CHAR=wood('char',(.052,.042,.040)); OAK=wood('oak',(.165,.100,.062))
ROPE=steel('rope',(.36,.27,.155),wear=.5,metal=0,rough=.9); CANVAS=steel('canvas',(.255,.235,.185),wear=.25,metal=0,rough=.95,tex=.8); STONE=steel('stone',(.215,.215,.225),wear=.5,metal=0,rough=.9); TAR=steel('tar',(.050,.046,.050),wear=.3,metal=0,rough=.7)
ICE=worn(steel('ice',(.150,.265,.345),lo=.8,wear=1.8,metal=0,rough=.16,tex=.75),(.80,.93,1)); ICE2=worn(steel('ice2',(.245,.385,.465),lo=.85,wear=1.6,metal=0,rough=.14,tex=.6),(.90,.97,1)); SNOW=worn(steel('snow',(.225,.290,.345),lo=.75,wear=.3,metal=0,rough=.95,tex=.4),(1,1,1)); COLD=worn(steel('cold',(.150,.175,.205),wear=1.1),(.72,.84,.92))
DEPTH=worn(steel('depth',(.105,.190,.250),lo=.9,wear=.2,metal=0,rough=.2,tex=.6),(.6,.8,.9))
OBS=worn(steel('obs',(.052,.040,.060),lo=.7,wear=1.2,metal=.05,rough=.42,tex=.9),(.42,.36,.42)); COAL=worn(steel('coal',(.030,.026,.028),lo=.5,wear=.5,metal=0,rough=.9),(.26,.18,.16)); SOOT=worn(steel('soot',(.088,.072,.074),wear=.9,rough=.6),(.50,.34,.27))
EMB=glow('emb',(1,.075,.014),.16); DIM=glow('dim',(1,.06,.012),.07); LAVA=glow('lava',(1,.17,.020),.92); WHITE=glow('white',(1,.24,.035),1.0)
def bolts(R,n,z,r=.055,m=None,off=.5,sq=False):
    for i in range(n):
        a=math.tau*(i+off)/n; x,y=math.cos(a)*R,math.sin(a)*R
        if sq: k=R/max(abs(x),abs(y)); x,y=x*k,y*k
        ball(V(x,y,z),r,m or EDGE,(1,1,.6))
def same(n0,g=None):                                # всё, что сделано после n0, - один предмет: без контуров внутри
    for o,_ in made[n0:]: o['gid']=n0 if g is None else g
def corners(x,z,r=.075,m=None): [ball(V(a*x,b*x,z),r,m or EDGE,(1,1,.6)) for a in(-1,1) for b in(-1,1)]
def frame(s,w,h,z,m,bev=.03):
    for q in(-1,1): box(V(0,q*(s/2-w/2),z),(s,w,h),m,bev=bev); box(V(q*(s/2-w/2),0,z),(w,s-2*w,h),m,bev=bev)
def planks(s,n,z,ms,turn=0,gap=.03,h=.16):
    w=s/n
    for i in range(n):
        x=-s/2+w*(i+.5); o=box(V(x,0,z+random.uniform(-.012,.012)) if not turn else V(0,x,z),((w-gap),s,h) if not turn else (s,w-gap,h),random.choice(ms),(0,0,random.uniform(-.008,.008)),.022)
        for q in(-1,1): ball(V(x,q*(s/2-.13),z+h/2) if not turn else V(q*(s/2-.13),x,z+h/2),.028,TAR,(1,1,.5))
def prism(pts,z0,z1,m,taper=.8,tip=(0,0),bev=.03):   # гранёный столб: низ по точкам, верх уже
    n=len(pts); vs=[(x,y,z0) for x,y in pts]+[(tip[0]+(x-tip[0])*taper,tip[1]+(y-tip[1])*taper,z1) for x,y in pts]; fs=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]
    me=bpy.data.meshes.new('p'); me.from_pydata(vs,[],fs); o=bpy.data.objects.new('p',me); bpy.context.collection.objects.link(o); bpy.context.view_layer.objects.active=o; done(o,m,bev)
    for f in o.data.polygons: f.use_smooth=False
    return o
def ngon(n,R,a0=0,j=0): return [(math.cos(a0+math.tau*i/n)*R*(1+random.uniform(-j,j)),math.sin(a0+math.tau*i/n)*R*(1+random.uniform(-j,j))) for i in range(n)]
def rock(at,r,m,j=.25,k=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=k,radius=r,location=at); o=bpy.context.object
    for v in o.data.vertices: v.co*=1+random.uniform(-j,j)
    o.rotation_euler=[random.uniform(0,6) for _ in range(3)]; done(o,m)
    for f in o.data.polygons: f.use_smooth=False
    return o
def gear(at,R,teeth,m,h=.16,sp=5,hub=None,turn=0.0):
    tor(at,R*.80,R*.17,m,(0,0,0),(1,1,.7)); cyl(at,R*.26,h*1.6,hub or EDGE,v=40,bev=.03)
    for k in range(teeth): g=math.tau*k/teeth+turn; box(at+V(math.cos(g)*R*.98,math.sin(g)*R*.98,0),(R*.26,math.tau*R/teeth*.50,h),m,(0,0,g),.02)
    for k in range(sp): g=math.tau*k/sp+turn; box(at+V(math.cos(g)*R*.50,math.sin(g)*R*.50,0),(R*.60,R*.15,h*.8),m,(0,0,g),.02)
def crack(pts,w,m,z): 
    for a,b in zip(pts,pts[1:]):
        d=b-a; box(V((a.x+b.x)/2,(a.y+b.y)/2,z),(d.length+w*.5,w*random.uniform(.6,1.15),.05),m,(0,0,math.atan2(d.y,d.x)),.0)
def drift(x,y,s,m,n=6):                             # намёрзший иней: плоская рваная корка, а не сугроб
    a0=math.atan2(y,x); cx,cy=(max(-.92,min(.92,v)) for v in (x*1.12,y*1.12)); J=[random.uniform(.55,1.15) for _ in range(13)]
    def f(u,v):
        t=u*13; i=int(t)%13; k=lerp(J[i],J[(i+1)%13],t-int(t)); a=math.tau*u; r=s*.52*k*v; px,py=cx+math.cos(a)*r*1.25,cy+math.sin(a)*r*.85; e=max(abs(px),abs(py)); return V(max(-1.0,min(1.0,px)),max(-1.0,min(1.0,py)),1.10-.05*v*v-.9*max(0,e-.90))
    sheet(f,78,7,m,.03,True)
S=1.84
# ================= Медная лига: котельная =================
def cop_block():                                    # паровой узел: чугунная тумба, медный купол со швами, вентиль
    box(V(0,0,.30),(S,S,.60),PLATE,bev=.09); corners(.76,.62,.085); cyl(V(0,0,.66),.80,.16,EDGE,bev=.04); bolts(.70,12,.76,.048); ball(V(0,0,.70),.60,COPPER,(1,1,.55))
    for i in range(3): a=math.pi*i/3; sheet(lambda u,v,a=a:V(math.cos(a)*(u-.5)*1.16-math.sin(a)*(v-.5)*.07,math.sin(a)*(u-.5)*1.16+math.cos(a)*(v-.5)*.07,.715+.335*math.sqrt(max(0,1-((u-.5)*1.16/.6)**2))),40,3,COPPER2,.025)
    cyl(V(0,0,1.05),.20,.14,EDGE,v=6,bev=.03); ball(V(0,0,1.12),.09,BRASS)
def cop_a():                                        # лоток с медными чушками
    box(V(0,0,.20),(S,S,.34),PINE[0],bev=.03); frame(S,.17,.62,.42,PINE[1]); 
    for q in(-1,1): box(V(q*.60,.92,.45),(.12,.04,.5),EDGE); box(V(q*.60,-.92,.45),(.12,.04,.5),EDGE)
    for r in range(2):
        for c in range(4):
            m=COPPER if (r*3+c)%3 else COPPER2; x=-.525+c*.35; y=-.36+r*.72; prism([(x-.15,y-.32),(x+.15,y-.32),(x+.15,y+.32),(x-.15,y+.32)],.44,.66,m,.72,(x,y),.02)
    for r in range(2): y=-.20+r*.42; prism([(-.62,y-.15),(.10,y-.15),(.10,y+.15),(-.62,y+.15)],.68,.90,COPPER,.76,(-.26,y),.02)
def cop_b():                                        # бухта медной трубы на поддоне
    planks(S,5,.14,PINE); [box(V(0,q*.62,.05),(S,.22,.12),PINE[0]) for q in(-1,0,1)]
    for i,r in enumerate((.76,.63,.50)): tor(V(0,0,.36+.035*i),r,.072,COPPER if i%2 else COPPER2,(0,0,0))
    for i,r in enumerate((.70,.56)): tor(V(.02,-.01,.48),r,.072,COPPER,(0,0,0))
    for i in range(3): g=math.tau*i/3+.4; box(V(math.cos(g)*.63,math.sin(g)*.63,.50),(.42,.085,.18),DEEP,(0,0,g),.02)
def cop_iron():                                     # окованный сундук с медными полосами
    box(V(0,0,.45),(S,S,.86),PLATE,bev=.07); [box(V(q*.50,0,.90),(.20,S+.03,.07),COPPER,bev=.02) for q in(-1,1)]; box(V(0,0,.91),(S+.03,.24,.07),COPPER,bev=.02); corners(.80,.90,.07); [ball(V(q*.5,y,.95),.042,EDGE,(1,1,.6)) for q in(-1,1) for y in(-.62,-.32,.32,.62)]
    cyl(V(0,0,.96),.23,.10,BRASS,v=48); cyl(V(0,0,1.02),.09,.06,TAR,v=24,bev=0); box(V(0,-.08,1.02),(.05,.16,.06),TAR,bev=0)
def grate(rim,bar,pit,n=7,rnd=True,z=.0):
    if rnd:
        cyl(V(0,0,-.05),.92,.10,rim,bev=.03); cyl(V(0,0,.0),.74,.06,pit,bev=.0); tor(V(0,0,.03),.79,.055,bar,(0,0,0)); bolts(.88,10,.02,.040,bar)
        for i in range(n): x=-.60+1.2*i/(n-1); h=2*math.sqrt(max(.02,.76**2-x*x)); box(V(x,0,.05),(.085,h,.07),bar,bev=.02)
        box(V(0,0,.07),(1.5,.09,.06),bar,bev=.02)
    else:
        box(V(0,0,-.05),(S,S,.10),rim,bev=.04); box(V(0,0,.0),(1.42,1.42,.06),pit,bev=0); frame(1.54,.09,.10,.03,bar); corners(.82,.02,.05,bar)
        for i in range(n): y=-.58+1.16*i/(n-1); box(V(0,y,.05),(1.42,.085,.07),bar,bev=.02)
def cop_trap(): grate(COPPER2,EDGE,TAR)
def cop_hot(): grate(COPPER2,EDGE,LAVA)
# ================= Портовая: цепной док =================
def dok_block():                                    # каменный причальный блок в железе
    box(V(0,0,.42),(S,S,.84),STONE,bev=.10)
    for a in(-1,1):
        for b in(-1,1): box(V(a*.70,b*.70,.80),(.46,.46,.13),PATINA,bev=.03); ball(V(a*.70,b*.70,.88),.075,EDGE,(1,1,.6))
    box(V(0,0,.86),(.62,.62,.10),PLATE,bev=.04); tor(V(0,.05,.99),.25,.062,EDGE,(.25,0,0)); box(V(0,-.20,.98),(.20,.12,.16),EDGE,bev=.03)
def dok_a():                                        # бочка: клёпки, обручи, пробка
    cyl(V(0,0,.42),.90,.80,OAK[0],bev=.03); R=.80; w=2*R/6
    for i in range(6):
        x=-R+w*(i+.5); h=2*math.sqrt(max(.03,R*R-x*x))-.02; box(V(x,0,.80),(w-.02,h,.07),OAK[(i*2)%3],bev=.015)
    tor(V(0,0,.86),.86,.062,EDGE,(0,0,0)); tor(V(0,0,.62),.92,.050,PATINA,(0,0,0)); box(V(0,.42,.86),(1.20,.17,.06),OAK[2],bev=.02); [ball(V(q*.5,.42,.89),.035,TAR,(1,1,.5)) for q in(-1,1)]; cyl(V(.10,-.28,.87),.11,.09,ROPE,v=24,bev=.02)
    for i in range(24): a=math.tau*i/24; box(V(math.cos(a)*.86,math.sin(a)*.86,.80),(.07,.21,.12),OAK[i%3],(0,0,a),.01)
def dok_b():                                        # тюк под брезентом, перетянутый канатом
    def f(u,v): x,y=(u-.5)*2,(v-.5)*2; k=max(abs(x),abs(y)); z=.92-.55*max(0,k-.80)**1.0/.2*.9+.035*math.sin(x*7+y*3)+.028*math.sin(y*9-x*4); return V(x*.95+.02*math.sin(y*8),y*.95+.02*math.sin(x*9),z)
    sheet(f,60,60,CANVAS,.03)
    def line(p): tube([V(*q) for q in p],[(.058,.058)]*len(p),ROPE,nv=60)
    for q in(-.36,.36): line([(q,-.98,.35),(q,-.84,.94),(q+.02,0,1.0),(q,.84,.94),(q,.98,.35)]); line([(-.98,q,.35),(-.84,q,.96),(0,q+.02,1.04),(.84,q,.96),(.98,q,.35)])
    for a in(-1,1):
        for b in(-1,1): ball(V(a*.37,b*.37,1.06),.095,ROPE,(1,1,.7))
def dok_iron():                                     # морской сундук: зелёная медь и железо
    box(V(0,0,.45),(S,S,.86),OAK[0],bev=.06); [box(V(q*.31,0,.89),(.58,S-.06,.05),OAK[1+(q>0)],bev=.02) for q in(-1,1)]; frame(S+.02,.20,.10,.90,PATINA); [box(V(0,y,.93),(S,.16,.07),PATINA,bev=.02) for y in(-.32,.32)]; corners(.82,.98,.06); box(V(0,-.72,.99),(.36,.34,.10),EDGE,bev=.03); cyl(V(0,-.70,1.05),.07,.04,TAR,v=20,bev=0)
def dok_post():                                     # кнехт с канатом
    cyl(V(0,0,.10),.88,.18,PLATE,bev=.05); bolts(.77,8,.20,.055)
    for i,r in enumerate((.60,.50,.55)): tor(V(.02*(i-1),.02*(1-i),.32+.13*i),r,.085,ROPE,(0,0,0))
    cyl(V(0,0,.55),.36,.6,EDGE,bev=.04); ball(V(0,0,.90),.42,PLATE,(1,1,.42)); tube([V(.55,-.12,.40),V(.78,-.34,.26),V(.86,-.62,.20),V(.70,-.86,.18)],[(.080,.080)]*4,ROPE,nv=30); tor(V(0,0,1.0),.20,.035,EDGE,(0,0,0))
# ================= Механическая: цех =================
def ceh_block():                                    # станина с шестернёй
    box(V(0,0,.32),(S,S,.64),PLATE,bev=.07); box(V(0,0,.66),(S-.26,S-.26,.06),DEEP,bev=.02); corners(.80,.66,.075); gear(V(0,0,.84),.72,14,EDGE,.20,5,IRON); cyl(V(0,0,1.02),.10,.10,BRASS,v=6,bev=.02)
def ceh_a():                                        # ящик с деталями: шестерёнки, болты, пружины
    box(V(0,0,.16),(S,S,.28),DEEP,bev=.02); frame(S,.18,.70,.44,OAK[1]); corners(.80,.80,.05,EDGE); [box(V(a*.80,b*.80,.81),(.30,.30,.04),PLATE,bev=.015) for a in(-1,1) for b in(-1,1)]
    gear(V(-.28,.26,.52),.42,10,EDGE,.12,4,BRASS,.2); gear(V(.36,-.20,.46),.34,9,IRON,.12,4,EDGE); gear(V(.34,.42,.40),.24,8,BRASS,.10,3); gear(V(-.36,-.42,.40),.26,8,EDGE,.10,3,IRON)
    for i in range(12): x,y=random.uniform(-.6,.6),random.uniform(-.6,.6); g=random.uniform(0,6); cyl(V(x,y,.42),.045,.24,random.choice((EDGE,BRASS,IRON)),(math.pi/2,0,g),12,.01); cyl(V(x+math.sin(g)*.12,y-math.cos(g)*.12,.42),.085,.07,EDGE,(math.pi/2,0,g),6,.01)
def ceh_b():                                        # катушка кабеля
    cyl(V(0,0,.12),.93,.14,OAK[0],bev=.02); cyl(V(0,0,.45),.62,.5,TAR,bev=0)
    R=.92; w=2*R/7
    for i in range(7): x=-R+w*(i+.5); h=2*math.sqrt(max(.03,R*R-x*x)); box(V(x,0,.76),(w-.02,h,.10),OAK[(i*2+1)%3],bev=.015)
    tor(V(0,0,.82),.90,.030,EDGE,(0,0,0)); cyl(V(0,0,.84),.27,.07,PLATE,bev=.02); cyl(V(0,0,.89),.13,.03,TAR,v=40,bev=0); bolts(.21,6,.88,.028)
    for i in range(3): a=math.tau*i/3+.5; cyl(V(math.cos(a)*.60,math.sin(a)*.60,.83),.075,.06,EDGE,v=6,bev=.015)
def ceh_iron():                                     # стальной ящик с рифлёной крышкой
    box(V(0,0,.45),(S,S,.86),PLATE,bev=.06); box(V(0,0,.90),(S-.30,S-.30,.05),DEEP,bev=.02)
    for i in range(6):
        for j in range(6): x,y=-.60+i*.24,-.60+j*.24; box(V(x,y,.935),(.15,.040,.03),EDGE,(0,0,math.pi/4*(1 if (i+j)%2 else -1)),.01)
    [box(V(q*.92,0,.86),(.10,.52,.12),EDGE,bev=.03) for q in(-1,1)]; corners(.81,.90,.065); box(V(0,0,.96),(.46,.30,.05),BRASS,bev=.02); box(V(0,0,.99),(.26,.06,.03),TAR,bev=0)
def drum(body,rim,cap,m2):                          # бак под давлением
    cyl(V(0,0,.42),.90,.80,body,bev=.10); tor(V(0,0,.82),.80,.070,rim,(0,0,0)); bolts(.80,16,.88,.045,m2); cyl(V(0,0,.88),.60,.14,cap,bev=.05); tor(V(0,0,.96),.40,.030,m2,(0,0,0))
def ceh_boiler():
    drum(PLATE,EDGE,steel('minium',(.36,.060,.030),wear=.9,metal=.2),EDGE); tor(V(0,0,1.10),.27,.045,BRASS,(0,0,0)); [box(V(math.cos(a)*.13,math.sin(a)*.13,1.10),(.26,.045,.04),BRASS,(0,0,a),.01) for a in(.3,.3+math.tau/3,.3+2*math.tau/3)]; ball(V(0,0,1.13),.07,EDGE); tube([V(.45,.45,.85),V(.64,.64,.90),V(.74,.74,.7)],[(.075,.075)]*3,COPPER,nv=20)
def ceh_trap(): grate(PLATE,EDGE,TAR,7,False)
def ceh_hot(): grate(PLATE,EDGE,LAVA,7,False)
# ================= Полярная: ледяная кузня =================
def shards(cx,cy,n,R,m,h=.5,r=.12):
    for i in range(n): a=random.uniform(0,6.3); d=random.uniform(.2,1)*R; x,y=cx+math.cos(a)*d,cy+math.sin(a)*d; prism(ngon(5,r*random.uniform(.7,1.3),a,.2),0,h*random.uniform(.6,1.2),m,.25,(math.cos(a)*r*.6,math.sin(a)*r*.6),.01) if False else spike(V(x,y,0),V(math.cos(a)*.5,math.sin(a)*.5,1),r*random.uniform(.8,1.3),h*random.uniform(.7,1.2),m)
def spike(at,d,r,h,m):
    bpy.ops.mesh.primitive_cone_add(radius1=r,radius2=.004,depth=h,location=at+d.normalized()*h*.5,vertices=5); o=bpy.context.object; o.rotation_mode='QUATERNION'; o.rotation_quaternion=V(0,0,1).rotation_difference(d.normalized())@Quaternion((0,0,1),random.uniform(0,6)); done(o,m)
    for f in o.data.polygons: f.use_smooth=False
def cube(m=None,s=S,z=.92,j=.045,tap=.86):              # глыба льда с неровным сколом
    p=[(-1,-1),(-.2,-1),(.6,-1),(1,-1),(1,-.3),(1,.5),(1,1),(.3,1),(-.5,1),(-1,1),(-1,.4),(-1,-.4)]; p=[(x*s/2*(1+random.uniform(-j,0)),y*s/2*(1+random.uniform(-j,0))) for x,y in p]; return prism(p,0,z,m or ICE,tap,(0,0),.05)
def veins(z,n=5,m=None,R=.72):
    n0=len(made)
    for i in range(n):
        a=random.uniform(0,6.3); p=V(math.cos(a)*R,math.sin(a)*R,0); pts=[p.copy()]
        for k in range(4): a2=math.atan2(-p.y,-p.x)+random.uniform(-.9,.9); p=p+V(math.cos(a2),math.sin(a2),0)*random.uniform(.14,.30); pts.append(p.copy())
        crack(pts,.020,m or ICE2,z)
    same(n0,1)
def led_block():                                    # ледяной столб, внутри вмёрзла наковальня
    box(V(0,0,.14),(S,S,.28),COLD,bev=.08); corners(.80,.30,.07,COLD); prism(ngon(7,.88,.3,.05),.2,1.0,ICE,.72,(0,0),.05); prism(ngon(6,.44,.1,.08),1.0,1.32,ICE2,.42,(.05,.05),.04)
    for a in(.5,1.9,3.3,4.6,5.6): spike(V(math.cos(a)*.62,math.sin(a)*.62,.3),V(math.cos(a)*.55,math.sin(a)*.55,1),.20,.95,ICE2)
    for x,y,s in((-.72,-.74,.8),(.70,.76,.7)): drift(x,y,s,SNOW)
def led_a():                                        # ледяная коробка: внутри видна вмёрзшая шестерня
    cube(); n0=len(made); prism(ngon(4,.98,math.pi/4,.02),.90,.95,ICE2,.96,(0,0),.02); n1=len(made); gear(V(.05,-.02,.945),.52,10,DEPTH,.03,4,DEPTH,.3); same(n1,n0); veins(.99,5); drift(-.58,.70,.9,SNOW,7); drift(.72,-.66,.6,SNOW,4)
def led_b():                                        # ледяная коробка в железных стяжках
    cube(None,S-.04); prism(ngon(4,.96,math.pi/4,.02),.90,.95,ICE2,.96,(0,0),.02); veins(.98,6)
    for q in(-.42,.42): box(V(q,0,.98),(.15,S+.02,.06),COLD,bev=.02); [ball(V(q,y,1.02),.040,COLD,(1,1,.6)) for y in(-.76,0,.76)]
    box(V(0,.0,1.0),(S+.02,.13,.05),COLD,bev=.02); drift(.60,.72,.9,SNOW,7); drift(-.74,-.2,.5,SNOW,4)
def led_iron():                                     # сундук, обросший льдом
    box(V(0,0,.42),(S-.14,S-.14,.82),COLD,bev=.06); frame(S-.12,.17,.10,.86,PLATE); box(V(0,0,.88),(.22,S-.12,.08),PLATE,bev=.02); cyl(V(0,0,.95),.24,.10,BRASS,v=48); cyl(V(0,0,1.01),.08,.05,TAR,v=20,bev=0)
    for a,b in((-1,-1),(1,-1),(1,1),(-1,1)): prism([(a*.70+x,b*.70+y) for x,y in ngon(5,.34,a+b,.18)],.2,1.0,ICE2,.60,(a*.74,b*.74),.03)
    drift(.05,.78,.9,SNOW,7)
def led_trap():                                     # решётка, из щелей торчит иней
    grate(COLD,EDGE,TAR,7,False)
    for i in range(16): x,y=random.uniform(-.62,.62),-.485+.193*random.randrange(6); spike(V(x,y,-.02),V(random.uniform(-.3,.3),random.uniform(-.3,.3),1),.050,.22,ICE2)
    for a,b in((-.78,-.72),(.74,.80)): drift(a,b,.55,SNOW,5)
def led_hot():                                      # сработала: ледяные иглы во все стороны
    grate(COLD,EDGE,ICE,7,False)
    for i in range(30): a=math.tau*i/30*2.4; r=.12+.52*(i/30); d=V(math.cos(a)*(.35+.9*i/30),math.sin(a)*(.35+.9*i/30),1); spike(V(math.cos(a)*r,math.sin(a)*r,-.05),d,.15,random.uniform(.9,1.35),ICE2 if i%3 else ICE)
def led_boiler(): drum(COLD,EDGE,ICE2,COLD); tor(V(0,0,1.08),.26,.045,BRASS,(0,0,0)); drift(-.5,.62,.8,SNOW,6)
# ================= Обсидиановая: сердце горна =================
def gor_block():                                    # обсидиановый столб в чугунном хомуте
    box(V(0,0,.12),(S,S,.24),SOOT,bev=.08); corners(.80,.26,.07,SOOT); prism(ngon(6,.92,.26,.05),.1,1.05,OBS,.66,(0,0),.03); prism(ngon(5,.42,.9,.12),1.04,1.34,OBS,.30,(-.06,.05),.02)
    for a in(.9,2.4,4.1,5.4): prism([(math.cos(a)*.72+x,math.sin(a)*.72+y) for x,y in ngon(5,.24,a,.15)],.1,.80,OBS,.35,(math.cos(a)*.66,math.sin(a)*.66),.02)
    tor(V(0,0,.42),.90,.050,SOOT,(0,0,0))
def gor_a():                                        # клеть с горящим углём
    box(V(0,0,.10),(S,S,.18),EMB,bev=.02)
    for i in range(52): x,y=random.uniform(-.74,.74),random.uniform(-.74,.74); rock(V(x,y,random.uniform(.28,.44)),random.uniform(.12,.19),COAL,.22,1)
    frame(S,.13,.72,.40,SOOT); [box(V(q*.31,0,.74),(.075,S,.07),SOOT,bev=.02) for q in(-1,1)]; [box(V(0,q*.31,.78),(S,.075,.07),SOOT,bev=.02) for q in(-1,1)]; corners(.84,.80,.08,SOOT); [ball(V(a*.31,b*.31,.83),.045,EDGE,(1,1,.6)) for a in(-1,1) for b in(-1,1)]
def gor_b():                                        # обугленный ящик: доски прогорели, в щелях тлеет
    box(V(0,0,.40),(S-.06,S-.06,.74),EMB,bev=.02); w=(S-.04)/6
    for i in range(6): x=-(S-.04)/2+w*(i+.5); g=random.choice((.03,.05,.09)); box(V(x,random.uniform(-.03,.03),.79),(w-g,S-.04,.09),CHAR[i%3],(0,0,random.uniform(-.02,.02)),.02)
    frame(S,.17,.10,.88,CHAR[1]); o=box(V(0,0,.88),(2.12,.19,.09),CHAR[2],(0,0,math.pi/4),.02); corners(.83,.95,.055,SOOT)
    for i in range(5): x,y=random.uniform(-.6,.6),random.uniform(-.6,.6); crack([V(x,y,0),V(x+random.uniform(-.1,.1),y+.13,0),V(x+random.uniform(-.1,.1),y+.24,0)],.030,EMB,.92 if abs(x-y)<.2 else .845)
def gor_iron():                                     # чёрный сундук, по замку видно жар
    box(V(0,0,.45),(S,S,.86),SOOT,bev=.07); frame(S+.02,.20,.09,.90,PLATE); box(V(0,0,.92),(.26,S,.08),PLATE,bev=.02); box(V(0,0,.93),(S,.26,.08),PLATE,bev=.02); corners(.82,.98,.07,EDGE); cyl(V(0,0,.99),.27,.10,SOOT,v=48); cyl(V(0,0,1.03),.10,.06,EMB,v=24,bev=0); tor(V(0,0,1.04),.19,.030,EDGE,(0,0,0))
def gor_boiler():                                   # тигель с расплавом: он взрывается, поэтому светится ярко
    cyl(V(0,0,.36),.92,.72,SOOT,bev=.09); cyl(V(0,0,.70),.68,.10,LAVA,bev=0); tor(V(0,0,.76),.78,.12,SOOT,(0,0,0)); bolts(.90,10,.72,.050)
    for i in range(7): a=random.uniform(0,6.3); r=random.uniform(.12,.46); prism([(math.cos(a)*r+x,math.sin(a)*r+y) for x,y in ngon(6,random.uniform(.10,.18),a,.25)],.74,.80,COAL,.9,(math.cos(a)*r,math.sin(a)*r),.01)
    for q in(-1,1): box(V(q*.94,0,.70),(.18,.42,.24),SOOT,bev=.05)
    box(V(.62,-.62,.72),(.34,.24,.16),SOOT,(0,0,-math.pi/4),.04)
def crust(live):                                    # корка над лавой: пластины и щели между ними
    random.seed(11); m=LAVA if live else EMB; cyl(V(0,0,-.05),.92,.06,LAVA if live else EMB,bev=0,v=48)
    pts=[]
    for i in range(400):
        p=(random.uniform(-.9,.9),random.uniform(-.9,.9))
        if math.hypot(*p)<.80 and all(math.hypot(p[0]-q[0],p[1]-q[1])>.36 for q in pts): pts.append(p)
    for x,y in pts:
        k=(.155 if live else .236)*random.uniform(.92,1.1); prism([(x+a,y+b) for a,b in ngon(7,k,random.uniform(0,1),.16)],-.02,.09,COAL,.86,(x,y),.015)
    n=18
    for i in range(n): a=math.tau*i/n+random.uniform(-.05,.05); prism([(math.cos(a)*.90+x,math.sin(a)*.90+y) for x,y in ngon(6,random.uniform(.13,.19),a,.2)],-.05,.13,OBS,.75,(math.cos(a)*.90,math.sin(a)*.90),.015)
def gor_trap(): crust(False)
def gor_hot(): crust(True)
# ================= борта: отрезок в 3.1 единицы, стыкуется сам с собой =================
def beam(m,m2,h=1.24): box(V(0,0,.25),(4.2,h,.5),m,bev=.06); [box(V(0,q*(h/2-.10),.53),(4.2,.12,.10),m2,bev=.03) for q in(-1,1)]
def clamp(m,h=1.30,w=.26): [(box(V(x,0,.60),(w,h,.22),m,bev=.04),[ball(V(x,q*h*.40,.73),.06,EDGE,(1,1,.6)) for q in(-1,1)]) for x in(-2.325,-.775,.775,2.325)]
def cop_wall(): beam(PLATE,EDGE); tube([V(-2.2,0,.62),V(0,0,.62),V(2.2,0,.62)],[(.21,.21)]*3,COPPER,nv=30); clamp(EDGE,.86)
def dok_wall(): beam(OAK[0],OAK[2]); [box(V(0,y,.54),(4.2,.34,.06),OAK[1+(y>0)],bev=.02) for y in(-.19,.19)]; clamp(PATINA)
def ceh_wall(): beam(PLATE,EDGE); box(V(0,0,.52),(4.2,.62,.04),DEEP,bev=0); [ball(V(-1.94+i*.3875,q*.39,.54),.045,EDGE,(1,1,.6)) for i in range(11) for q in(-1,1)]; clamp(EDGE,1.28,.18)
def led_wall():
    beam(COLD,COLD); clamp(PLATE,1.28,.20)
    def f(u,v): x=-1.55+3.1*u; e=.14*math.sin(math.tau*u*2)+.09*math.sin(math.tau*u*5+1)+.05*math.sin(math.tau*u*9+2); return V(x,lerp(.66,.10+e,v),.80-.20*v*v)
    sheet(f,80,7,ICE2,.03)
def gor_wall():
    beam(SOOT,SOOT); box(V(0,0,.50),(4.2,.40,.06),DIM,bev=0)
    for i in range(12): x=-1.55+3.1*(i+.5)/12; prism([(x+a,b) for a,b in ngon(5,.17,i,.2)],.45,.62,OBS,.8,(x,0),.02)
    clamp(SOOT,1.28,.24)
def led_post():                                     # каток: тёмный гладкий лёд, клетка к клетке
    box(V(0,0,-.1),(2.04,2.04,.2),DEPTH,bev=0); n0=len(made); veins(.012,3,ICE,.9); same(n0,0)
# ---------- новые вещи Котельной для пробного кадра: разная форма, высота и следы ударов
def cop_a1():                                       # тот же лоток с чушками после удара: борт выломан, чушки съехали
    box(V(0,0,.20),(S,S,.34),PINE[0],bev=.03); s,w,h=S,.17,.62
    box(V(0,s/2-w/2,.42),(s,w,h),PINE[1],bev=.03); box(V(-(s/2-w/2),0,.42),(w,s-2*w,h),PINE[1],bev=.03)
    prism([(-.92,-.92),(-.20,-.92),(-.34,-.76),(-.92,-.75)],.10,.72,PINE[1],1,(0,0),.01); prism([(.52,-.92),(.92,-.92),(.92,-.75),(.62,-.75)],.10,.52,PINE[1],1,(0,0),.01); box(V(s/2-w/2,.30,.42),(w,.86,h),PINE[1],bev=.03)
    for x,y,a in((-.45,.36,.1),(.0,.42,-.05),(.42,.30,.35),(-.40,-.30,-.2),(.15,-.42,.6)): o=prism([(x-.15,y-.32),(x+.15,y-.32),(x+.15,y+.32),(x-.15,y+.32)],.40,.62,COPPER if a>0 else COPPER2,.72,(x,y),.02)
    box(V(.36,-1.02,.06),(.60,.13,.10),PINE[2],(.0,.1,.4),.01); box(V(-.10,-1.10,.05),(.40,.11,.08),PINE[1],(0,0,-.5),.01)
def cop_tall():                                     # высокий ящик с раскосами
    box(V(0,0,.72),(S-.10,S-.10,1.36),PINE[0],bev=.02)
    for z in(.12,1.36): frame(S,.20,.20,z,PINE[1])
    for a in(-1,1):
        for b in(-1,1): box(V(a*(S/2-.10),b*(S/2-.10),.74),(.20,.20,1.40),PINE[2],bev=.02)
    planks(S-.40,4,1.44,PINE,0,.03,.06); box(V(0,-S/2+.03,.74),(1.72,.09,.20),PINE[2],(0,.62,0),.01); box(V(S/2-.03,0,.74),(.09,1.72,.20),PINE[2],(.62,0,0),.01)
    for q in(-1,1): ball(V(q*.66,-S/2-.02,.30 if q>0 else 1.18),.045,TAR)
def cop_keg():                                      # медный котелок-бочонок, стоит, с краником
    cyl(V(0,0,.60),.80,1.10,COPPER,bev=.14); 
    for z in(.16,.60,1.04): tor(V(0,0,z),.81,.055,EDGE,(0,0,0))
    cyl(V(0,0,1.18),.56,.08,COPPER2,bev=.03); bolts(.66,10,1.18,.045); cyl(V(0,0,1.26),.16,.14,EDGE,v=6,bev=.03); tor(V(0,0,1.42),.24,.045,BRASS,(0,0,0)); box(V(0,0,1.42),(.44,.06,.05),BRASS,bev=.01); cyl(V(0,0,1.36),.05,.16,BRASS,v=16,bev=0)
    cyl(V(0,-.86,.34),.10,.26,BRASS,(math.pi/2,0,0),20,.02); box(V(0,-.98,.46),(.26,.06,.06),BRASS,bev=.01)
def cop_coal():                                     # вагонетка с углём: внутри ещё тлеет
    box(V(0,0,.22),(1.50,1.60,.24),PLATE,bev=.04); prism([(-.80,-.86),(.80,-.86),(.80,.86),(-.80,.86)],.34,.98,PLATE,1.12,(0,0),.03); frame(1.94,.14,.12,1.00,EDGE); box(V(0,0,.92),(1.62,1.62,.06),COAL,bev=0)
    random.seed(4)
    for i in range(34): x,y=random.uniform(-.68,.68),random.uniform(-.68,.68); rock(V(x,y,1.02+.22*max(0,1-math.hypot(x,y)/.8)),random.uniform(.13,.23),COAL if i%5 else EMB,.22,1)
    for q in(-1,1):
        for z in(-1,1): cyl(V(q*.84,z*.50,.24),.25,.12,EDGE,(0,math.pi/2,0),32,.02); ball(V(q*.92,z*.50,.24),.07,BRASS)
    for q in(-.5,0,.5): box(V(q,-.90,.68),(.09,.05,.58),EDGE,bev=.01)
def cop_oven():                                     # печь: чугун, топка светится
    box(V(0,0,.60),(S,S,1.20),PLATE,bev=.10); frame(S+.06,.18,.14,1.18,EDGE); cyl(V(.0,.30,1.36),.40,.34,PLATE,bev=.03); tor(V(0,.30,1.54),.40,.06,EDGE,(0,0,0)); cyl(V(0,.30,1.50),.30,.10,TAR,bev=0)
    box(V(0,-S/2-.02,.56),(1.10,.10,.80),EDGE,bev=.04); box(V(0,-S/2-.08,.56),(.86,.06,.58),LAVA,bev=0)
    for i in range(-2,3): box(V(i*.18,-S/2-.13,.56),(.055,.05,.62),TAR,bev=.01)
    corners(.76,1.24,.07); box(V(0,-S/2-.10,.12),(1.2,.16,.08),EDGE,bev=.02)

globals()[WHAT]()
area((0,0,14),(0,0,0),5.0,1250,(.97,.97,1)); area((-8,8,8),(0,0,0),3.5,1100,(.96,.96,1)); area((7,-7,9),(0,0,0),5,300,(1,.94,.90))
shoot(OUT,PCT,IDS,90,(0,0,0),3.1,3.1,.75)
