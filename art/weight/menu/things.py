# Вещи сцены меню: площадка, колесо, цепь, плита арены, ядра у ног, подвесной груз. Всё чугунное, той же краской, что и боец.
# things.py вещь выход процент [id]
from forge import *
WHAT,OUT,PCT=sys.argv[1],sys.argv[2],int(sys.argv[3]); IDS=len(sys.argv)>4 and sys.argv[4]=='id'
REPO=os.path.abspath(HERE+'../../..')+'/'
P=26; C,Sn=math.cos(math.radians(P)),math.sin(math.radians(P))
PLATE=steel('plate',(.215,.195,.200)); EDGE=steel('edge',(.36,.31,.285),wear=1.2); DEEP=steel('deep',(.10,.090,.094),wear=.6); WOOD=steel('wood',(.30,.155,.075),wear=.5,metal=0,rough=.75); STONE=steel('stone',(.30,.285,.265),wear=.8,metal=0,rough=.8)
def lights(warm=1.0,cold=1.0,under=1.0):
    area((-9,-8,13),(0,0,0),3.0,4300*cold,(.96,.95,1)); area((9,5.0,5.0),(0,0,-.3),2.5,1500*warm,(1,.27,.035)); area((3,-3.5,-9),(0,0,-1),7,900*under,(1,.25,.05)); area((2,-11,7),(0,0,0),7,240,(.95,.88,.90))
def lug(at,turn=0):                                 # ухо для цепи
    box(at+V(0,0,-.26),(.46,.52,.86),EDGE,(0,0,turn),.07); tor(at+V(0,0,.30),.25,.078,EDGE); rivet(at+V(0,-.28,-.12),.07); rivet(at+V(0,-.28,-.46),.07)
if WHAT=='plate':                                   # площадка бойца
    def disc(u,v,r0=0.0,r1=2.55,z=0): a=math.tau*u; r=lerp(r0,r1,v); return V(math.sin(a)*r,-math.cos(a)*r,z)
    cyl(V(0,0,-.24),2.62,.48,PLATE,bev=.09); cyl(V(0,0,-.72),2.18,.56,DEEP,bev=.12); cyl(V(0,0,-1.18),1.5,.44,DEEP,bev=.12)
    for k in range(12):                             # верх собран из сегментов, как пол арены
        a0,a1=math.tau*(k+.035)/12,math.tau*(k+.965)/12
        sheet(lambda u,v,a0=a0,a1=a1:V(math.sin(lerp(a0,a1,u))*lerp(1.42,2.30,v),-math.cos(lerp(a0,a1,u))*lerp(1.42,2.30,v),.035),10,5,PLATE,.07)
        a=(a0+a1)/2; ball(V(math.sin(a)*2.12,-math.cos(a)*2.12,.075),.062,IRON,(1,1,.55)); 
    sheet(lambda u,v:disc(u,v,.0,1.30,.03),96,6,DEEP,.06,True); tor(V(0,0,.06),1.34,.050,EDGE,(0,0,0)); tor(V(0,0,.05),2.46,.085,EDGE,(0,0,0)); tor(V(0,0,.05),.62,.030,PLATE,(0,0,0))
    for k in range(8):
        a=math.tau*(k+.5)/8; box(V(math.sin(a)*2.60,-math.cos(a)*2.60,-.24),(.36,.32,.64),EDGE,(0,0,-a+0),.06); rivet(V(math.sin(a)*2.79,-math.cos(a)*2.79,-.24),.065)
    for q in(-1,1): lug(V(q*2.72,0,.10))
    tor(V(0,0,-1.55),.26,.085,EDGE); lights(); shoot(OUT,PCT,IDS,P,(0,0,-.42),6.5,3.6)
elif WHAT=='chain':                                 # отрезок цепи: ровно периодом закольцуется в игре
    chain([V(0,0,-4.6),V(0,0,4.6)],.36); lights(under=.3); shoot(OUT,PCT,IDS,P,(0,0,0),.9,6.6)
elif WHAT.startswith('wheel'):                      # колесо; число - на сколько кадров повёрнуто (десять кадров на пятую часть оборота)
    g0=-math.tau/5*int(WHAT[5:] or 0)/10
    a=(math.pi/2,0,0)
    for y in(-.17,.17): tor(V(0,y,0),.74,.080,EDGE,a)
    cyl(V(0,0,0),.70,.22,DEEP,a)
    for k in range(5):
        g=math.tau*k/5+.3+g0; d=V(math.cos(g),0,math.sin(g)); o=box(d*.44+V(0,-.10,0),(.56,.16,.17),PLATE,(0,-g,0),.05); ball(d*.60+V(0,-.19,0),.062,IRON,(1,.6,1))
        ball(d*.0+V(math.cos(g+.628)*.47,-.105,math.sin(g+.628)*.47),.10,DEEP,(1,.4,1))
    cyl(V(0,-.02,0),.27,.42,EDGE,a,48,.05); cyl(V(0,-.27,0),.14,.12,BRASS,a,6,.03)
    lights(under=.4); shoot(OUT,PCT,IDS,P,(0,0,0),1.9,1.9)
elif WHAT=='back':
    def gear(at,R,teeth,m,rim=.18,sp=6,turn=0.0):
        a=(math.pi/2,0,0); y=at.y
        tor(at,R*(1-rim/2),R*rim*.42,m,a,(1,1,1)); cyl(at,R*.24,.7,EDGE,a,48,.08); cyl(at+V(0,-.32,0),R*.10,.3,BRASS,a,6,.04)
        for k in range(teeth): g=math.tau*k/teeth+turn; box(at+V(math.cos(g)*R*1.03,0,math.sin(g)*R*1.03),(R*.13,.55,math.tau*R/teeth*.52),m,(0,-g,0),.05)
        for k in range(sp): g=math.tau*k/sp+turn; box(at+V(math.cos(g)*R*.56,0,math.sin(g)*R*.56),(R*.68,.32,R*.11),m,(0,-g,0),.05); 
        for k in range(sp*2): g=math.tau*(k+.5)/(sp*2)+turn; rivet(at+V(math.cos(g)*R*(1-rim/2),-R*rim*.42,math.sin(g)*R*(1-rim/2)),.09)
    for i in range(-5,6):                           # стена из плит
        for j in range(-2,3): box(V(i*2.6+(j%2)*1.3,7,j*2.5),(2.5,.3,2.4),DEEP,bev=.06); [rivet(V(i*2.6+(j%2)*1.3+a*1.1,6.8,j*2.5+b*1.05),.07) for a in(-1,1) for b in(-1,1)]
    gear(V(8.4,4,.6),3.3,22,PLATE,turn=.06); gear(V(3.9,4.3,-3.3),2.1,14,PLATE,sp=5,turn=.2); gear(V(-3.3,4.2,3.9),2.5,16,PLATE,sp=5); gear(V(-10.6,4,-1.6),2.9,20,PLATE)
    for x in(-12.0,-6.9,5.4,12.1): box(V(x,3,0),(.55,.16,12),EDGE); box(V(x-.32,2.9,0),(.12,.5,12),PLATE); box(V(x+.32,2.9,0),(.12,.5,12),PLATE); [rivet(V(x+q*.14,2.9,-5.6+i*.75),.06) for i in range(16) for q in(-1,1)]
    box(V(0,3.2,4.95),(26,.3,.5),PLATE); box(V(0,2.95,5.2),(26,.6,.12),EDGE); box(V(0,2.95,4.7),(26,.6,.12),EDGE)
    for x,z in((-5.2,-.6),(1.6,1.5),(6.6,-1.9),(10.9,2.0)):      # цепи с крюками
        chain([V(x,1.8,5.6),V(x,1.8,z)],.42); tor(V(x,1.8,z-.26),.20,.07,LINK); tor(V(x,1.8,z-.72),.30,.085,EDGE)
    for x,r in((-9.0,.32),(-8.2,.20),(2.9,.24)): cyl(V(x,5.6,0),r,12,PLATE,bev=.0); [tor(V(x,5.6,z),r*1.15,.08,EDGE,(0,0,0)) for z in(-3.6,-.8,2.0,4.4)]
    area((-2,-6,-9),(0,5,1),12,5200,(1,.24,.045)); area((9,-3,-8),(8,5,0),6,2400,(1,.22,.035)); area((-7,-9,11),(0,5,0),7,1300,(.80,.86,1)); shoot(OUT,PCT,IDS,0,(0,0,0),25.8,10.8,.25)
elif WHAT=='bracket':                               # балка, на которой висит колесо
    box(V(0,.42,1.3),(.42,.16,3.0),PLATE); box(V(0,.42,2.2),(2.6,.22,.42),PLATE); lights(under=.4); shoot(OUT,PCT,IDS,P,(0,0,1.2),2.8,3.0)
elif WHAT.startswith('ball'):                       # ядро у ног; ноль - середина ядра
    k=int(WHAT[4:]); r=.60; BALL=steel('ball',(.145,.130,.135),wear=1.1,rough=.36); tor(V(-.13,-.10,r+.13),.155,.055,LINK,(math.pi/2-.2,0,.5)); cyl(V(-.10,-.08,r+.0),.15,.16,EDGE,(0,-.12,0),32,.03)
    if k==0: ball(V(0,0,0),r,BALL)
    elif k==1:
        ball(V(0,0,0),r*.95,DEEP)
        for j in range(12):
            a0=math.tau*j/12
            sheet(lambda u,v,a0=a0:V(math.sin(a0+(u-.5)*.40)*math.sin(.12+v*2.90),-math.cos(a0+(u-.5)*.40)*math.sin(.12+v*2.90),math.cos(.12+v*2.90))*(r*(1+.045*(1-(2*u-1)**2))),12,30,BALL,.05)
    elif k==2:
        ball(V(0,0,0),r*.88,BALL); g=(1+5**.5)/2
        pts=[(0,a,b*g) for a in(-1,1) for b in(-1,1)]+[(a,b*g,0) for a in(-1,1) for b in(-1,1)]+[(a*g,0,b) for a in(-1,1) for b in(-1,1)]+[(a,b,c) for a in(-1,1) for b in(-1,1) for c in(-1,1)]
        Q=Quaternion((1,.3,.2),.35)
        for p in pts:
            d=(Q@V(*p)).normalized(); bpy.ops.mesh.primitive_cone_add(radius1=.13,radius2=.004,depth=.34,location=d*(r*.88+.13),vertices=24); o=bpy.context.object; o.rotation_mode='QUATERNION'; o.rotation_quaternion=d.to_track_quat('Z','Y'); done(o,EDGE); ring_=tor(d*(r*.88+.0),.13,.03,BALL,(0,0,0)); ring_.rotation_mode='QUATERNION'; ring_.rotation_quaternion=d.to_track_quat('Z','Y')
    elif k==3:                                      # жернов: каменный круг с насечкой и бронзовой втулкой
        ax=(math.pi/2-.10,0,.28); q=__import__('mathutils').Euler(ax).to_matrix(); cyl(V(0,0,0),r*1.02,.50,STONE,ax,64,.07); 
        for j in range(12): a=math.tau*j/12; o=box(q@V(math.cos(a)*.36,math.sin(a)*.36,.245),(.40,.05,.04),DEEP,(0,0,0),.012); o.rotation_mode='QUATERNION'; o.rotation_quaternion=q.to_quaternion()@Quaternion((0,0,1),a+.45)
        o=box(q@V(0,0,.24),(.26,.26,.10),BRASS,bev=.03); o.rotation_mode='QUATERNION'; o.rotation_quaternion=q.to_quaternion(); tor(V(0,0,0),r*1.03,.035,EDGE,ax)
    else:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2,radius=r*1.03,location=(0,0,0),rotation=(.3,.2,.4)); o=bpy.context.object; done(o,BALL)
        for f in o.data.polygons: f.use_smooth=False
        b=o.modifiers.new('b','BEVEL'); b.width=.018; b.segments=2
    lights(under=.25); shoot(OUT,PCT,IDS,14,(0,0,.08),1.75,1.75)
elif WHAT=='dummy':                                 # чучело для разминки: ставится на плиту вместо кубка
    CLOTH=steel('cloth',(.34,.23,.12),wear=.5,metal=0,rough=.9);
    cyl(V(0,0,.14),.62,.28,PLATE,bev=.06); box(V(0,0,1.35),(.26,.26,2.5),WOOD,bev=.05); box(V(0,-.02,1.95),(2.1,.24,.26),WOOD,(0,.03,0),.05)
    ball(V(0,-.05,1.55),.56,CLOTH,(1,.8,1.22)); tor(V(0,-.05,1.86),.47,.055,LINK,(.05,0,0),(1,.8,1)); tor(V(0,-.05,1.30),.50,.055,LINK,(-.05,0,0),(1,.8,1))
    ball(V(0,-.03,2.78),.42,PLATE); box(V(0,-.40,2.80),(.46,.10,.10),DEEP,bev=.02); tor(V(0,-.03,2.50),.30,.07,EDGE,(0,0,0))
    for q in(-1,1): tor(V(q*1.0,-.05,1.66),.15,.05,LINK); ball(V(q*1.0,-.05,1.24),.24,DEEP)
    for r,m in((.36,RED),(.22,CLOTH),(.10,RED)): sheet(lambda u,v,r=r:V(math.sin(math.tau*u)*r*v,-.52-.012*(.4-r)*10,1.55+math.cos(math.tau*u)*r*v),40,3,m,.02,True)
    lights(under=.5); shoot(OUT,PCT,IDS,P,(0,0,1.45),2.9,4.0)
elif WHAT.startswith('duel'):
    k=int(WHAT[4:]); tone=[(.23,.215,.225),(.62,.17,.055),(.80,.32,.045),(.66,.70,.78),(1.0,.37,.008)][k]; trim=[(.42,.37,.34),(.30,.27,.27),(.21,.19,.20),(.20,.34,.55),(.55,.045,.02)][k]
    BODY=steel('shield',tone,metal=.45,rough=.36,wear=.8,lo=.72); TRIM=steel('trim',trim,metal=.4,rough=.42); BALL=steel('ball',(.16,.145,.15),wear=1.1,rough=.36)
    for q in(-1,1):                                 # цепи крест-накрест за щитом, на концах ядра
        chain([V(-q*1.02,.42+q*.10,1.28),V(-q*.55,.40+q*.10,.62),V(q*.55,.30+q*.10,-.52),V(q*1.02,.05,-1.00)],.34); tor(V(-q*1.10,.42+q*.10,1.42),.20,.065,LINK); ball(V(q*1.16,-.10,-1.30),.40,BALL); tor(V(q*1.06,-.06,-.92),.13,.05,LINK,(math.pi/2,0,.4))
    def dome(u,v,r=1.12,e=.36): a=math.tau*u; return V(math.sin(a)*r*v,-e*(1-v*v)**.5*1.0-.02,math.cos(a)*r*v)
    sheet(lambda u,v:dome(u,lerp(.02,1,v)),96,24,BODY,.05,True); tor(V(0,-.04,0),1.12,.105,TRIM); tor(V(0,-.30,0),.50,.060,TRIM)
    for j in range(4):                              # четыре ребра от умбона к ободу
        a=math.tau*(j+.5)/4; d=V(math.sin(a),0,math.cos(a)); n=V(math.cos(a),0,-math.sin(a))
        sheet(lambda u,v,d=d,n=n:d*lerp(.42,1.08,v)+n*(u-.5)*(.20-.06*v)+V(0,-.36*max(0,1-lerp(.42,1.08,v)**2/1.25)**.5-.055,0),6,14,TRIM,.05); ball(d*.74+V(0,-.36*(1-.44)**.5-.10,0),.055,IRON)
    for j in range(12): a=math.tau*j/12; ball(V(math.sin(a)*1.12,-.15,math.cos(a)*1.12),.055,IRON,(1,.7,1))
    ball(V(0,-.30,0),.36,BALL if k<4 else TRIM,(1,.75,1)); 
    lights(under=.35,warm=.7); shoot(OUT,PCT,IDS,8,(0,0,-.03),3.6,3.6)
elif WHAT.startswith('slab'):                       # плита арены на углах: рамка с карты, пол и ящики из самой игры
    k=int(WHAT[4:]); from PIL import Image
    kinds=[['P','A','A','P','B','I','O','P','A','B'],['P','A','I','P','B','O','G','P','I','A'],['P','B','G','P','O','I','A','P','G','B'],['P','A','M','P','I','B','M','P','A','B'],['X','A','I','X','B','X','A','X','I','B'],[],[],[]][k]
    H=math.pi/4; R=3.78; s=R*math.sqrt(2)
    box(V(0,0,-.34),(s,s,.68),PLATE,(0,0,H),.08); box(V(0,0,-.92),(s*.80,s*.80,.60),DEEP,(0,0,H),.10); box(V(0,0,-1.32),(s*.42,s*.42,.40),DEEP,(0,0,H),.10)
    bpy.ops.mesh.primitive_plane_add(size=s*.955,location=(0,0,.012),rotation=(0,0,H)); top=bpy.context.object
    def paint(path,light):
        m=bpy.data.materials.new('top'); m.use_nodes=True; n=m.node_tree.nodes; t=n.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(path); b=n['Principled BSDF']; b.inputs['Roughness'].default_value=.62; b.inputs['Specular IOR Level'].default_value=.25; L=m.node_tree.links.new; L(t.outputs['Color'],b.inputs['Base Color']); L(t.outputs['Color'],b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value=light; return m
    top.data.materials.append(paint(HERE+'src/top%d.webp'%k,.16)); made.append((top,PLATE)); u=s*.955
    def at(i,j): return V(math.cos(H)*i-math.sin(H)*j,math.sin(H)*i+math.cos(H)*j,0)*u
    if k==5:                                        # дуэль: два столба, как в самой арене дуэли
        kinds=['P','P']
    cells=[(-.21,.21),(.21,-.21)] if k==5 else [(-.255,.255),(-.10,.255),(.10,.255),(.255,.255),(-.255,.0),(.255,.03),(-.255,-.255),(-.03,-.255),(.12,-.255),(.255,-.255)]
    n=.60
    for (i,j),g in zip(cells,kinds):
        c=at(i,j)
        if g=='G':                                  # решётка лежит в полу
            bpy.ops.mesh.primitive_plane_add(size=n,location=c+V(0,0,.03),rotation=(0,0,H)); o=bpy.context.object; o.data.materials.append(paint(HERE+'src/cap_G.webp',.2)); made.append((o,PLATE)); continue
        h={'A':.52,'B':.52,'I':.50,'P':.60,'X':.46,'O':.40,'M':.42}[g]; m={'A':WOOD,'B':WOOD,'I':PLATE,'P':EDGE,'X':PLATE,'O':DEEP,'M':DEEP}[g]
        box(c+V(0,0,h/2),(n,n,h),m,(0,0,H),.05)
        if g in 'AB':                               # чугунные рёбра по углам ящика
            for q in((-1,-1),(1,-1),(1,1),(-1,1)): d=Quaternion((0,0,1),H)@V(q[0]*n*.47,q[1]*n*.47,0); box(c+d+V(0,0,h/2),(.10,.10,h+.03),PLATE,(0,0,H),.02)
        bpy.ops.mesh.primitive_plane_add(size=n*.985,location=c+V(0,0,h+.012),rotation=(0,0,H)); o=bpy.context.object; o.data.materials.append(paint(HERE+'src/cap_%s.webp'%g,.12)); made.append((o,m))
        if g=='O': ball(c+V(0,0,h),.24,BRASS,(1,1,.55)); 
        if g=='X':
            for (dx,dy,hh,r0) in((0,0,.52,.13),(.13,.06,.34,.09),(-.12,.05,.30,.08)):
                bpy.ops.mesh.primitive_cone_add(radius1=r0,radius2=.0,depth=hh,location=c+V(dx,dy,h+hh/2-.02),vertices=6,rotation=(dy*2,-dx*2,.4)); o=bpy.context.object; ICE=bpy.data.materials.get('ice') or bpy.data.materials.new('ice'); ICE.use_nodes=True; b=ICE.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(.16,.42,.80,1); b.inputs['Roughness'].default_value=.18; b.inputs['Emission Color'].default_value=(.10,.35,.8,1); b.inputs['Emission Strength'].default_value=.35; o.data.materials.append(ICE); made.append((o,ICE))
    if k==7: tor(V(0,0,.05),1.75,.06,EDGE,(0,0,0)); tor(V(0,0,.05),1.05,.05,EDGE,(0,0,0))
    for q in(-1,1): lug(V(q*3.84,0,.02))
    for j in range(9):
        for q in(-1,1): f=(j+.5)/9;  rivet(V(q*R*(1-f)+q*.03,-R*f-.03,-.34),.075)
    tor(V(0,0,-1.75),.24,.08,EDGE); lights(warm=1.1,under=1.4); shoot(OUT,PCT,IDS,P,(0,0,-.35),8.6,5.0)
