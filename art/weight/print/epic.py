# Большие вещи длинного матча, строго сверху, 2 единицы = клетка: железный великан по частям, контейнер крана, поезд, трубы.
# Снимаются через snap.py epic имя выход процент. Великан смотрит на -y, как бойцы; поезд едет на +x.
EMBER_=glow('ember_',(1,.23,.03),1.0); W_=3.4; H_=3.4
def barrel(a,b,r,m,rib,k=3):                        # бочка на боку: обечайка, обручи, заклёпки
    d=b-a; tube([a,a.lerp(b,.12),a.lerp(b,.5),a.lerp(b,.88),b],[(r*.86,r*.86),(r,r),(r*1.03,r*1.03),(r,r),(r*.86,r*.86)],m,.06,nv=40)
    for e,s in((a,-1),(b,1)): ball(e,r*.86,m,(.55,1,1) if abs(d.x)>abs(d.y) else (1,.55,1))
    q=V(0,0,1).rotation_difference(d.normalized())
    for i in range(k):
        c=a.lerp(b,(i+.5)/k); o=tor(c,r*1.04,.075,rib,(0,0,0)); o.rotation_mode='QUATERNION'; o.rotation_quaternion=q
        for j in range(-3,4): g=math.radians(j*24); p=V(math.sin(g)*r*1.06,0,math.cos(g)*r*1.06) if abs(d.y)>abs(d.x) else V(0,math.sin(g)*r*1.06,math.cos(g)*r*1.06); ball(c+p+d.normalized()*.14,.05,EDGE); ball(c+p-d.normalized()*.14,.05,EDGE)
def gi_body(torn=False):
    global W_,H_; W_=H_=7.0
    # хребет и грудная плита
    prism([(-1.35,-1.25),(1.35,-1.25),(1.75,-.35),(1.55,1.15),(-1.55,1.15),(-1.75,-.35)],-.4,.55,IRON,.90,bev=.10)
    prism([(-.95,-1.50),(.95,-1.50),(1.15,-.55),(.62,.10),(-.62,.10),(-1.15,-.55)],.50,.86,IRON,.84,(0,-.6),.07); box(V(0,-.62,.90),(.13,1.45,.10),EDGE,bev=.03)
    for q in(-1,1):
        for y in(-1.25,-.85,-.45): ball(V(q*.74,y,.86),.065,EDGE)
    # плечи: два котла поперёк
    for q in(-1,1):
        if torn and q>0:                             # обшивка сорвана: видны шестерни
            cyl(V(2.20,-.05,.30),.98,.50,DARK,bev=.05); gear(V(2.05,.10,.66),.72,14,EDGE,.18,5,BRASS); gear(V(2.72,-.62,.58),.42,10,BRASS,.16,4,EDGE,.2); sh=[(1.45,.70),(2.0,1.02),(2.65,.80),(2.45,.52),(2.2,.62),(1.9,.40)]; prism(sh,.55,.95,IRON,.92,(2.1,.72),.04)
            tube([V(1.5,-.8,.5),V(1.9,-1.05,.62),V(2.4,-1.0,.55)],[(.09,.09)]*3,COPPER,nv=20)
        else:
            barrel(V(q*2.18,-.98,.42),V(q*2.18,.90,.42),.86,IRON,EDGE,3); cyl(V(q*2.18,-.05,1.27),.30,.16,EDGE,bev=.04,v=8); cyl(V(q*2.18,-.05,1.38),.15,.12,BRASS,bev=.03,v=6)
    # топка на спине: круглая дверца, внутри жар
    cyl(V(0,1.22,.42),1.02,.62,IRON,bev=.07); tor(V(0,1.22,.74),.92,.105,EDGE,(0,0,0)); cyl(V(0,1.22,.73),.80,.06,EMBER_,bev=0)
    for i in range(-2,3): box(V(i*.29,1.22,.80),(.105,1.62*math.sqrt(max(.05,1-(i*.29/.86)**2)),.10),DARK,bev=.02)
    box(V(0,1.22,.84),(1.62,.13,.10),DARK,bev=.02); bolts(.92,14,.84,.055)
    # две трубы
    for q in(-1,1):
        c=V(q*1.02,.42,.95); cyl(c,.36,.70,IRON,bev=.04,v=40); tor(c+V(0,0,.36),.34,.075,EDGE,(0,0,0)); cyl(c+V(0,0,.345),.27,.04,TAR,bev=0,v=40)
        tube([V(q*.80,1.0,.80),V(q*1.15,1.15,.78),V(q*1.50,.85,.62),V(q*1.55,.30,.55)],[(.10,.10)]*4,COPPER,nv=30)
    tor(V(0,-.30,.80),.62,.10,EDGE,(0,0,0)); cyl(V(0,-.30,.78),.54,.06,TAR,bev=0)
def gi_body2(): gi_body(True)
def gi_head():                                      # шлем-колокол с забралом и двумя клыками
    global W_,H_; W_=H_=3.0
    tube([V(0,0,-.30),V(0,0,.10),V(0,0,.52),V(0,0,.82),V(0,0,.95)],[(.86,.92),(.80,.86),(.66,.70),(.38,.40),(.10,.10)],IRON,.05,nv=50); tor(V(0,0,-.26),.88,.085,EDGE,(0,0,0),(1,1.06,1))
    prism([(-.60,-1.18),(.60,-1.18),(.74,-.60),(-.74,-.60)],-.30,.24,IRON,.86,(0,-.8),.05); box(V(0,-1.02,.26),(.86,.12,.08),EMBER_,bev=0)
    for q in(-1,1): tube([V(q*.62,-.70,.05),V(q*.86,-1.00,.05),V(q*.78,-1.36,.10)],[(.15,.15),(.11,.11),(.012,.012)],BONE,nv=30)
    tube([V(0,-.86,.34),V(0,-.40,.78),V(0,0,1.0),V(0,.45,.74),V(0,.88,.05)],[(.09,.09)]*5,EDGE,nv=40)
    for i in range(10): a=math.tau*(i+.5)/10; ball(V(math.cos(a)*.74,math.sin(a)*.79,.26),.05,EDGE)
def gi_arm():                                       # поршень и кулак-молот; растёт от плеча к -y
    global W_,H_; W_=H_=4.0
    cyl(V(0,1.35,0),.46,.60,IRON,bev=.06,v=40); tor(V(0,1.35,.30),.34,.07,EDGE,(0,0,0)); ball(V(0,1.35,.32),.15,BRASS)
    for q in(-1,1): tube([V(q*.20,1.1,.05),V(q*.20,.30,.05)],[(.11,.11)]*2,EDGE,nv=10)
    tube([V(0,1.1,.02),V(0,.2,.02)],[(.17,.17)]*2,BRASS,nv=10)
    prism([(-.62,.42),(.62,.42),(.80,-.20),(-.80,-.20)],-.42,.46,IRON,.90,(0,.1),.07); box(V(0,.12,.49),(1.10,.13,.06),EDGE,bev=.02)
    prism([(-.86,-.24),(.86,-.24),(.96,-.90),(.78,-1.42),(-.78,-1.42),(-.96,-.90)],-.50,.56,IRON,.88,(0,-.8),.09)
    for i in range(4): x=-.66+i*.44; box(V(x,-1.30,.40),(.36,.56,.38),IRON,bev=.10); ball(V(x,-1.02,.60),.08,EDGE)
    tube([V(.86,-.40,.1),V(1.02,-.76,.2),V(.80,-1.10,.42)],[(.19,.19),(.20,.20),(.15,.15)],IRON,nv=20)
    bolts(.30,6,.58,.05); [o.__setattr__('location',o.location+V(0,-.62,0)) for o,_ in made[-6:]]
def gi_foot():
    global W_,H_; W_=H_=3.0
    prism([(-.58,.95),(.58,.95),(.66,-.55),(.40,-1.10),(-.40,-1.10),(-.66,-.55)],-.3,.20,IRON,.88,bev=.08); [box(V(0,-.62+i*.34,.24),(1.05-i*.04,.13,.08),EDGE,bev=.02) for i in range(4)]; cyl(V(0,.55,.25),.34,.30,DARK,bev=.04,v=40)
def gi_ball():                                      # его ядро: чугун в двух обручах, кольцо цепи
    global W_,H_; W_=H_=3.0
    ball(V(0,0,0),1.0,IRON); [tor(V(0,0,0),1.0,.09,EDGE,(0,math.pi/2,g)) for g in(math.pi/4,-math.pi/4)]; cyl(V(0,0,.98),.30,.14,EDGE,bev=.04,v=8); cyl(V(0,0,1.06),.16,.10,BRASS,bev=.03,v=6)
    for g in range(4): a=math.pi/2*g; tip_=V(math.cos(a)*.78,math.sin(a)*.78,.62); ball(tip_,.13,EDGE)
    tor(V(1.20,0,0),.22,.075,DARK,(0,0,0))
def ep_box():                                       # контейнер 3x2: рифлёный бок не виден, крыша - волной; упоры по углам
    global W_,H_; W_,H_=6.0,4.0
    box(V(0,0,.30),(5.74,3.74,.60),PATINA,bev=.05)
    for i in range(21): box(V(-2.50+i*.25,0,.64),(.12,3.30,.10),PATINA,bev=.03)
    for q in(-1,1): box(V(0,q*1.78,.68),(5.74,.18,.16),EDGE,bev=.03); box(V(q*2.78,0,.68),(.18,3.74,.16),EDGE,bev=.03)
    for a in(-1,1):
        for b in(-1,1): box(V(a*2.68,b*1.68,.74),(.40,.40,.26),PLATE,bev=.04); cyl(V(a*2.68,b*1.68,.88),.09,.03,TAR,bev=0,v=20)
    box(V(-.02,0,.71),(2.10,1.70,.04),ROPE,bev=.01); tor(V(0,0,.75),.52,.075,TAR,(0,0,0)); box(V(0,0,.75),(.12,1.24,.06),TAR,bev=0); box(V(0,.40,.75),(.66,.12,.06),TAR,bev=0)      # трафарет: якорь в круге
def ep_hook():                                      # траверса крана: рама, четыре стропы, блок посередине
    global W_,H_; W_,H_=6.0,4.0
    for q in(-1,1): box(V(0,q*1.55,.2),(5.30,.26,.26),PLATE,bev=.04); box(V(q*2.50,0,.2),(.26,3.30,.26),PLATE,bev=.04)
    box(V(0,0,.25),(5.0,.34,.30),PLATE,bev=.05)
    for a in(-1,1):
        for b in(-1,1): tube([V(a*2.45,b*1.50,.4),V(a*.25,b*.20,1.0)],[(.055,.055)]*2,EDGE,nv=8); ball(V(a*2.45,b*1.50,.38),.13,BRASS)
    cyl(V(0,0,.95),.55,.40,COPPER,bev=.06,v=48); tor(V(0,0,1.16),.40,.07,EDGE,(0,0,0)); cyl(V(0,0,1.16),.14,.14,BRASS,bev=.03,v=6)
def ep_loco():                                      # паровоз 5x2: котёл, труба, колпак, будка с углём; нос вправо
    global W_,H_; W_,H_=10.0,4.0
    box(V(0,0,-.05),(9.4,3.30,.30),PLATE,bev=.05); [box(V(x,q*1.62,.10),(1.0,.26,.24),DARK,bev=.04) for x in(-3.4,-1.6,.2,2.0) for q in(-1,1)]
    prism([(3.9,-1.60),(4.95,-.45),(4.95,.45),(3.9,1.60)],-.2,.30,EDGE,.90,(4.2,0),.05); [box(V(4.30,y,.34),(.90-abs(y)*.35,.10,.06),DARK,bev=.01) for y in(-1.0,-.6,-.2,.2,.6,1.0)]
    barrel(V(-1.6,0,.85),V(3.7,0,.85),1.12,IRON,EDGE,5); cyl(V(2.9,0,2.0),.50,.60,IRON,bev=.05,v=48); tor(V(2.9,0,2.30),.48,.09,EDGE,(0,0,0)); cyl(V(2.9,0,2.29),.38,.04,TAR,bev=0,v=40)
    ball(V(1.3,0,1.95),.44,BRASS,(1,1,.7)); ball(V(-.1,0,1.95),.36,BRASS,(1,1,.7)); [tube([V(-1.4,q*.95,1.35),V(1.2,q*1.0,1.30),V(3.4,q*.92,1.35)],[(.07,.07)]*3,COPPER,nv=30) for q in(-1,1)]
    box(V(-2.95,0,1.75),(2.30,3.30,.40),IRON,bev=.10); box(V(-2.95,0,1.98),(1.5,1.5,.06),EDGE,bev=.02); [ball(V(-2.95+a*1.0,b*1.48,1.96),.06,EDGE) for a in(-1,0,1) for b in(-1,1)]
    box(V(-4.35,0,.4),(.55,2.7,.5),DARK,bev=.04)
def ep_wagon():                                     # вагон 4x2 с чушками
    global W_,H_; W_,H_=8.0,4.0
    box(V(0,0,0),(7.4,3.30,.40),PLATE,bev=.05); [box(V(0,q*1.58,.45),(7.4,.16,.6),EDGE,bev=.03) for q in(-1,1)]; [box(V(q*3.62,0,.45),(.16,3.30,.6),EDGE,bev=.03) for q in(-1,1)]; box(V(0,0,.21),(7.0,2.98,.04),TAR,bev=0)
    for i in range(9):
        for j in range(3): o=box(V(-2.96+i*.74,-.96+j*.96,.45+random.uniform(0,.12)),(.56,.84,.34),COPPER if (i+j)%4 else BRASS,(0,0,random.uniform(-.07,.07)),.09)
    [box(V(q*3.88,0,.1),(.36,.30,.26),DARK,bev=.04) for q in(-1,1)]
def ep_rail():                                      # путь: клетка в длину, две в ширину
    global W_,H_; W_,H_=2.0,4.0
    for x in(-.5,.5): box(V(x,0,-.1),(.46,3.60,.14),CHAR[1],bev=.03)
    for q in(-1,1):
        box(V(0,q*1.20,.05),(2.06,.13,.20),EDGE,bev=0); box(V(0,q*1.20,-.02),(2.06,.34,.06),PLATE,bev=0); [ball(V(x,q*1.20+r,.03),.05,EDGE) for x in(-.5,.5) for r in(-.26,.26)]
def ep_pipe(burst=False):                           # труба: клетка вдоль x, фланец посередине; прорыв - рваная дыра
    global W_,H_; W_,H_=2.0,2.0
    if not burst:
        tube([V(-1.05,0,.1),V(0,0,.1),V(1.05,0,.1)],[(.52,.52)]*3,COPPER,nv=20)
        for x in(-.16,.16): o=cyl(V(x,0,.1),.70,.16,EDGE,(0,math.pi/2,0),bev=.03)
        for j in range(-2,3): g=math.radians(j*30); ball(V(0,math.sin(g)*.60,.1+math.cos(g)*.60),.07,DARK)
        return
    for q in(-1,1): tube([V(q*1.05,0,.1),V(q*.62,0,.1)],[(.52,.52),(.56,.56)],COPPER,nv=8)
    cyl(V(0,0,-.1),.62,.06,TAR,bev=0)
    for i in range(9):
        a=math.tau*i/9; r=.60; c=V(math.cos(a)*r,math.sin(a)*r,.05); prism([(c.x+math.cos(a+k)*w,c.y+math.sin(a+k)*w) for k,w in((0,.36),(2.2,.20),(-2.2,.20))],.0,.22+.1*(i%2),COPPER,.7,(c.x+math.cos(a)*.2,c.y+math.sin(a)*.2),.02)
def ep_pipe2(): ep_pipe(True)
def plus(x,y,k=.42):                                # крест 4x4 клетки без углов, углы скруглены; меньше нуля - внутри
    def b(w,h): qx,qy=abs(x)-w+k,abs(y)-h+k; return math.hypot(max(qx,0),max(qy,0))+min(max(qx,qy),0)-k
    d1,d2=b(3.9,1.95),b(1.95,3.9); h=max(0,.9-abs(d1-d2))/.9; return min(d1,d2)-h*h*.9*.25
def rim_(d,n=240):                                  # точки контура на расстоянии d внутрь
    out=[]
    for i in range(n):
        a=math.tau*i/n; r=5.2
        while plus(math.cos(a)*r,math.sin(a)*r)>-d and r>.1: r-=.02
        out.append((math.cos(a)*r,math.sin(a)*r))
    return out
def ep_lava():                                      # выплеск лавы: корка плавает островами, у берега сплошная, по краю обсидиан
    global W_,H_; W_=H_=9.2
    random.seed(5); prism(rim_(0),-.12,-.04,LAVA,1,(0,0),0)
    pts=[]
    for i in range(9000):
        x,y=random.uniform(-4,4),random.uniform(-4,4); d=-plus(x,y)
        if d<.30: continue
        gap=.60+.26*min(1.8,d)
        if all(math.hypot(x-q[0],y-q[1])>(gap+q[2])/2 for q in pts): pts.append((x,y,gap,d))
    for x,y,gap,d in pts: k=(.37 if d<.8 else .39-.05*min(1.8,d))*random.uniform(.80,1.16); prism([(x+a,y+b) for a,b in ngon(random.choice((5,6,7)),k,random.uniform(0,1),.24)],-.04,.10,COAL,.86,(x,y),.015)
    R=rim_(.04,96)
    for i in range(0,96): 
        x,y=R[i]; 
        if i and math.hypot(x-R[last][0],y-R[last][1])<.36: continue
        last=i; prism([(x+a,y+b) for a,b in ngon(6,random.uniform(.20,.31),i,.22)],-.05,random.uniform(.12,.22),OBS,.72,(x,y),.015)
# ---------- вещи способностей: чёрное железо с холодной медью ----------
def tr_hook():                                      # гарпун: гранёное жало, два зубца назад, обойма и кольцо цепи; смотрит на -y
    global W_,H_; W_=H_=3.0
    prism([(0,-1.28),(.34,-.34),(.20,-.12),(-.20,-.12),(-.34,-.34)],-.16,.20,IRON,.42,(0,-.5),.03)
    for q in(-1,1): prism([(q*.22,-.40),(q*.86,.30),(q*.62,.36),(q*.16,.02)],-.10,.14,IRON,.72,(q*.42,.02),.03)
    tube([V(0,-.14,0),V(0,.92,0)],[(.15,.15)]*2,IRON,nv=16)
    for y in(.04,.30,.56): tor(V(0,y,0),.17,.055,COPPER,(math.pi/2,0,0))
    tor(V(0,1.10,.02),.20,.075,EDGE,(0,0,0)); box(V(0,-.72,.17),(.05,.62,.05),EDGE,bev=.01)
def jaw_(open_):                                    # капкан: две дуги с зубьями, пластина посередине, две пружины
    global W_,H_; W_=H_=3.0
    for q in(-1,1): box(V(q*1.08,0,-.06),(.50,.26,.10),IRON,bev=.04); tor(V(q*1.16,0,.02),.15,.055,COPPER,(0,0,0)); ball(V(q*.88,0,.04),.09,EDGE)
    if open_:
        tor(V(0,0,0),.80,.085,IRON,(0,0,0)); cyl(V(0,0,-.02),.30,.10,IRON,bev=.03,v=8); tor(V(0,0,.05),.22,.045,COPPER,(0,0,0)); ball(V(0,0,.07),.08,EDGE)
        for q in(-1,1): box(V(0,q*.53,-.05),(.10,.50,.06),IRON,bev=.02)
        for k in range(16):
            if k%8==0: continue
            g=math.tau*k/16; bpy.ops.mesh.primitive_cone_add(radius1=.115,radius2=.01,depth=.40,location=(math.cos(g)*.66,math.sin(g)*.66,.10),vertices=12); o=bpy.context.object; done(o,BONE); o.rotation_mode='QUATERNION'; o.rotation_quaternion=V(0,0,1).rotation_difference(V(-math.cos(g),-math.sin(g),.35).normalized())
    else:
        for q in(-1,1):
            tube([V(-.86,0,.05),V(-.60,q*.17,.26),V(0,q*.24,.36),V(.60,q*.17,.26),V(.86,0,.05)],[(.10,.10)]*5,IRON,nv=24)
            for k in range(-3,4):
                x=k*.21+(.05 if q>0 else -.05); bpy.ops.mesh.primitive_cone_add(radius1=.09,radius2=.01,depth=.42,location=(x,q*.07,.40),vertices=12); o=bpy.context.object; done(o,BONE); o.rotation_mode='QUATERNION'; o.rotation_quaternion=V(0,0,1).rotation_difference(V(0,-q,.18).normalized())
def tr_snare(): jaw_(True)
def tr_snap(): jaw_(False)
def tr_slab():                                      # железная стена: щит на клетку, рама, косынки, заклёпки
    global W_,H_; W_=H_=2.4
    box(V(0,0,0),(1.90,1.90,.50),IRON,bev=.06); frame(1.90,.24,.14,.30,EDGE,.03); n=len(made)
    for q in(-1,1): box(V(0,0,.30),(2.05,.20,.10),COPPER,(0,0,q*math.pi/4),.02)
    cyl(V(0,0,.36),.34,.16,IRON,bev=.04,v=8); cyl(V(0,0,.46),.17,.10,COPPER,bev=.03,v=6); corners(.80,.40,.085,EDGE)
    for a in(-1,1):
        for b in(-.27,.27): ball(V(a*.80,b,.40),.055,EDGE); ball(V(b,a*.80,.40),.055,EDGE)
def tr_clasp():                                     # ошейник связки: кольцо вокруг бойца, замок впереди
    global W_,H_; W_=H_=4.0
    tor(V(0,0,0),1.32,.12,IRON,(0,0,0),(1,1,1.4))
    for k in range(12): g=math.tau*(k+.5)/12; ball(V(math.cos(g)*1.32,math.sin(g)*1.32,.14),.055,EDGE)
    prism([(-.32,-1.72),(.32,-1.72),(.38,-1.20),(-.38,-1.20)],-.16,.24,IRON,.90,(0,-1.45),.05); cyl(V(0,-1.46,.26),.13,.10,COPPER,bev=.02,v=6); tor(V(0,-1.80,.04),.16,.06,EDGE,(0,0,0))
    box(V(0,1.32,.04),(.46,.34,.26),COPPER,bev=.05)
def tr_mirror():                                    # зеркало: восемь полированных пластин в железной оправе вокруг бойца
    global W_,H_; W_=H_=4.4
    for k in range(8):
        g=math.tau*(k+.5)/8; u=V(math.cos(g),math.sin(g),0); w=V(-u.y,u.x,0); f=lambda r,t:(u.x*r+w.x*t,u.y*r+w.y*t)
        prism([f(1.42,-.52),f(1.42,.52),f(1.86,.68),f(1.86,-.68)],-.10,.12,IRON,.98,(u.x*1.6,u.y*1.6),.03); prism([f(1.50,-.44),f(1.50,.44),f(1.78,.55),f(1.78,-.55)],.12,.18,ICE2,.96,(u.x*1.64,u.y*1.64),.02)
        g=math.tau*k/8; ball(V(math.cos(g)*1.70,math.sin(g)*1.70,.12),.10,COPPER)
globals()[WHAT]()
area((0,0,14),(0,0,0),5.0,1250,(.97,.97,1))
shoot(OUT,PCT,IDS,90,(0,0,0),W_,H_,.75)
