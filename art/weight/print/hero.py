# Боец афиши: снимает части анфас для гравюры. Фигура та же, что в бою (fighter.py), голова своя.
# hero.py suit0..4 | helm0..8 | ball0..4 | cloth | chest0..1  папка_снимков  [процент]     -> _c свет, _d глубина, _i предметы, .txt материалы
import sys, os, math
HERE=os.path.dirname(os.path.abspath(__file__))+'/'; sys.path.insert(0,HERE)
WHAT,OUTD=sys.argv[1],sys.argv[2]; PCT=int(sys.argv[3]) if len(sys.argv)>3 else 190
SUIT={'suit0':'pads','suit1':'caps,boiler','suit2':'coils','suit3':'padl,apron','suit4':'anvil'}
PARTS_=('legs,torso,skirt,cloth,arms,chain,'+SUIT[WHAT]) if WHAT in SUIT else 'cloth' if WHAT=='cloth' else 'none'
__file__=HERE+'forge.py'; exec(compile(open(HERE+'forge.py').read(),'forge','exec'))
sys.argv=['x','none',PARTS_,'/dev/null','100']
src=open(HERE+'fighter.py').read().replace('from forge import *','')
src=src.replace('z=4.80-v*3.02','z=4.80-v*1.42')                # спереди фартук до пояса: ниже видно накидку
exec(compile(src,'fighter','exec'))
GLOW=bpy.data.materials.new('eye'); GLOW.use_nodes=True; _p=GLOW.node_tree.nodes['Principled BSDF']; _p.inputs['Base Color'].default_value=(1,.8,.5,1); _p.inputs['Emission Color'].default_value=(1,.62,.22,1); _p.inputs['Emission Strength'].default_value=2.2
A=V(-1.36,-.42,2.62); B=V(1.00,-1.02,3.16); KB=V(1.62*LEAN+.10,-1.42,.50)
def body():
    arm(-1,V(-1.02,0,4.75),V(-1.24,.12,3.86),V(-1.35,-.26,3.02),V(-1.38,-.44,2.5),0.18)
    arm(1,V(1.02,0,4.75),V(1.34,.10,3.92),V(1.20,-.66,3.36),V(1.00,-1.10,3.10),-0.30)
    fit(made[:])
    for p,z in LATER: chain([shape(x) for x in p],z)
    S0,S1=shape(V(-1.44,-.46,1.94)),shape(V(-1.44,-.46,2.55)); a,b=shape(A+V(.08,-.12,-.14)),shape(B+V(-.16,-.10,-.12)); c=shape(B+V(.12,-.08,-.18)); R=V(1.62*LEAN+.08,-1.40,1.10)
    chain([S0,S1],.215); chain(sag(a,b,1.05),.215); chain(sag(c,R,.10,12),.215)
def cut(o,cutters):
    for c in cutters:
        b=o.modifiers.new('c','BOOLEAN'); b.object=c; b.operation='DIFFERENCE'; b.solver='EXACT'; c.hide_render=True; c.hide_viewport=True
    for i in range(len(made)-1,-1,-1):
        if any(made[i][0]==c for c in cutters): made.pop(i)
def thick(o,t=.07): s=o.modifiers.new('t','SOLIDIFY'); s.thickness=t; s.offset=-1; return o
def skull(m=IRON,top=.74,low=.80,wide=.66,deep=.70,chin=.30,end=.90):          # общий череп: купол и сужение к подбородку
    def f(u,v):
        a=math.tau*u; t=math.pi*lerp(.004,end,v); z=math.cos(t); r=math.sin(t)**.86; k=1-chin*max(0,-z)**1.3; return V(math.sin(a)*r*wide*k,-math.cos(a)*r*deep*k-.10*max(0,-z)*max(0,math.cos(a))**2,z*(top if z>0 else low))
    return thick(sheet(f,96,48,m,.0,True))
def lathe(pr,m,n=96,t=.06):                         # тело вращения: [(радиус, высота)]
    def f(u,v): i=min(len(pr)-2,int(v*(len(pr)-1))); k=v*(len(pr)-1)-i; r,z=[lerp(pr[i][j],pr[i+1][j],k) for j in(0,1)]; a=math.tau*u; return V(math.sin(a)*r,-math.cos(a)*r,z)
    return thick(sheet(f,n,(len(pr)-1)*6+1,m,.0,True),t)
def inside(): ball(V(0,.10,-.04),1,SKIN,(.50,.36,.56))
def slots(xs,z,w,h,y=-.7): return [box(V(x,y,z),(w,.9,h),DARK,bev=0) for x in xs]
def arch(a,r,ry,z,m,t=.04,n=11): tube([V(math.sin(-a+2*a*k/(n-1))*r,-math.cos(-a+2*a*k/(n-1))*ry,z) for k in range(n)],[(t,t)]*n,m,nv=44)
def studs(R,Ry,z,k,s=.040,a0=0): [ball(V(math.sin(a0+math.tau*i/k)*R,-math.cos(a0+math.tau*i/k)*Ry,z),s,EDGE) for i in range(k)]
def face(h):
    if h==0:                                        # рогатый: купол, ребро, прорезь, дыхание, рога
        d=skull(); cs=[box(V(0,-.70,.02),(.98,.9,.135),DARK,bev=.0)]
        for q in(-1,1):
            for i in range(3):
                for j in range(2): cs.append(cyl(V(q*(.20+i*.105),-.6,-.27-j*.115),.030,.9,DARK,(math.pi/2,0,0),16,0))
        cut(d,cs); box(V(0,-.38,.02),(1.02,.03,.075),GLOW,bev=0); inside()
        for z in(.115,-.075): arch(.86,.665,.715,z,EDGE)
        tube([V(0,-.735,.15),V(0,-.70,.36),V(0,-.50,.62),V(0,-.22,.775),V(0,.12,.80),V(0,.45,.66)],[(.070,.055)]*6,EDGE,nv=40); box(V(0,-.775,-.36),(.085,.12,.56),EDGE,(-.16,0,0),.03)
        for q in(-1,1): tube([V(q*.60,-.34,.14),V(q*.52,-.50,-.18),V(q*.33,-.68,-.52),V(q*.05,-.80,-.70)],[(.030,.030)]*4,EDGE,nv=30)
        for q in(-1,1):
            ball(V(q*.60,-.37,.22),.05,EDGE); tube([V(q*.52,.02,.26),V(q*.66,.02,.33)],[(.215,.215),(.18,.18)],EDGE,.04,nv=5)
            P=[V(q*(.58+.60*math.sin(t*1.9)),.02-.30*t*t,.28+.10*t+1.10*t*t) for t in[k/14 for k in range(15)]]; tube(P,[((.19*(1-k/14)**.75+.004)*(1+.05*(k%2)),)*2 for k in range(15)],IVORY,nv=70)
    if h==1:                                        # решётка: гладкий купол, лицо закрыто прутьями
        lathe([(.02,.82),(.24,.79),(.44,.68),(.58,.50),(.655,.28),(.67,.08)],IRON); band(.17,.02,(.70,.73),(.71,.74),EDGE,thick=.06); studs(.72,.75,.095,14)
        ball(V(0,.10,-.20),1,SKIN,(.62,.52,.66)); lathe([(.62,.06),(.62,-.40),(.50,-.80),(.02,-.80)],SKIN,60,.02).location.y=.05
        for q in(-1,1): box(V(q*.235,-.70,-.13),(.21,.03,.085),GLOW,(0,-q*.25,0),0)
        for k in range(7):
            a=-1.02+k*.34; x=math.sin(a)*.70; y=-math.cos(a)*.76; tube([V(x,y,.03),V(x*1.04,y*1.05,-.22),V(x*.98,y*1.02,-.50),V(x*.74,y*.86,-.78)],[(.046,.046)]*4,EDGE,nv=26)
        arch(1.15,.735,.80,-.30,EDGE,.042); arch(1.25,.53,.67,-.78,IRON,.075); tube([V(0,-.75,.17),V(0,-.70,.40),V(0,-.46,.70),V(0,0,.86)],[(.052,.04)]*4,EDGE,nv=30)
        for q in(-1,1): tube([V(q*.68,-.12,.05),V(q*.66,-.16,-.40),V(q*.50,-.34,-.78)],[(.09,.13)]*3,IRON,nv=24)
    if h==2:                                        # колокол: юбка с раструбом и прорезь буквой Т
        d=lathe([(.02,1.02),(.20,.98),(.34,.86),(.44,.62),(.50,.30),(.56,-.05),(.66,-.36),(.84,-.62),(.90,-.70)],IRON); cut(d,[box(V(0,-.6,.18),(.72,.9,.13),DARK,bev=0),box(V(0,-.6,-.06),(.14,.9,.44),DARK,bev=0)])
        box(V(0,-.30,.18),(.74,.03,.07),GLOW,bev=0); inside(); tor(V(0,0,-.72),.90,.075,BRASS,(0,0,0)); tor(V(0,0,-.50),.755,.030,EDGE,(0,0,0)); tor(V(0,0,.50),.475,.035,EDGE,(0,0,0)); tor(V(0,-.02,1.17),.155,.055,BRASS,(math.pi/2,0,.3)); studs(.80,.80,-.60,16,.032,.1)
        for q in(-1,1): box(V(q*.40,-.40,.18),(.05,.10,.24),EDGE,(0,0,q*.75),.01)
        box(V(0,-.52,.285),(.80,.06,.05),EDGE,bev=.015)
    if h==3:                                        # клин: гранёный нос, глаза уголком
        me=bpy.data.meshes.new('k'); q_=[(0,.0,1.16),(0,-.80,.16),(.68,.04,.12),(0,.72,.06),(-.68,.04,.12),(0,-.92,-.30),(.52,-.14,-.52),(-.52,-.14,-.52),(0,-.60,-.92),(0,.5,-.6)]
        me.from_pydata(q_,[],[(0,1,2),(0,2,3),(0,3,4),(0,4,1),(1,5,6,2),(4,7,5,1),(5,8,6),(7,8,5),(2,6,9,3),(3,9,7,4),(6,8,9),(8,7,9)]); o=bpy.data.objects.new('k',me); bpy.context.collection.objects.link(o); done(o,IRON)
        for f in me.polygons: f.use_smooth=False
        tube([V(0,-.03,1.12),V(0,-.42,.66),V(0,-.79,.20)],[(.045,.05)]*3,EDGE,nv=20)
        for q in(-1,1):
            box(V(q*.32,-.505,.055),(.56,.07,.115),SKIN,(0,-q*.30,q*.86),0); box(V(q*.32,-.53,.055),(.44,.05,.055),GLOW,(0,-q*.30,q*.86),0); box(V(q*.33,-.50,.165),(.62,.08,.05),EDGE,(0,-q*.30,q*.86),.015)
            for j in range(3): box(V(q*(.25-.02*j),-.62+.02*j,-.34-j*.12),(.30-.04*j,.05,.045),SKIN,(0,-q*.42,q*.80),0)
        tube([V(0,-.93,-.12),V(0,-.94,-.32),V(0,-.62,-.90)],[(.035,.04)]*3,EDGE,nv=20)
    if h==4:                                        # вентиль: паровой котелок с двумя манометрами
        d=lathe([(.02,.58),(.50,.57),(.60,.50),(.60,-.70)],IRON); cut(d,slots([-.20,-.10,0,.10,.20],-.44,.045,.24)); inside()
        for z in(.50,-.70): tor(V(0,0,z),.62,.070,EDGE,(0,0,0)); studs(.66,.66,z+(.075 if z>0 else .0),16,.034,.1)
        cyl(V(0,0,.72),.10,.36,BRASS,v=24,bev=.02); w=V(0,-.06,.98)
        rx=.34; q_=Matrix.Rotation(rx,3,'X'); tor(w,.52,.062,BRASS,(rx,0,0)); ball(w,.12,BRASS,(1,1,.7))
        for i in range(4): a=math.tau*i/4+.5; o=box(w+q_@V(math.cos(a)*.26,math.sin(a)*.26,0),(.50,.085,.06),BRASS,bev=.02); o.rotation_mode='QUATERNION'; o.rotation_quaternion=q_.to_quaternion()@Quaternion((0,0,1),a)
        for q in(-1,1):
            c=V(q*.27,-.58,.10); cyl(c,.235,.20,EDGE,(math.pi/2,0,q*.32),40,.02); cyl(c+V(q*.03,-.10,0),.185,.05,BONE,(math.pi/2,0,q*.32),40,0); cyl(c+V(q*.035,-.13,0),.085,.04,GLOW,(math.pi/2,0,q*.32),30,0); tor(c+V(q*.03,-.12,0),.195,.030,BRASS,(math.pi/2,0,q*.32))
        tube([V(.50,.2,.3),V(.70,.1,.5),V(.80,.0,.78),V(.96,-.02,.80)],[(.085,.085)]*4,EDGE,nv=24); tor(V(.97,-.02,.80),.085,.03,BRASS,(0,math.pi/2,0))
    if h==5:                                        # шип: корона шипов, злые глаза
        d=skull(chin=.40,wide=.60); cs=[]
        for q in(-1,1): cs.append(box(V(q*.24,-.6,.06),(.50,.9,.15),DARK,(0,-q*.36,0),0))
        cut(d,cs+slots([-.18,-.09,0,.09,.18],-.42,.040,.24)); inside()
        for q in(-1,1): box(V(q*.24,-.40,.06),(.44,.03,.07),GLOW,(0,-q*.36,0),0); tube([V(0,-.74,.03),V(q*.28,-.66,.21),V(q*.56,-.36,.34)],[(.05,.045)]*3,EDGE,nv=24)
        for i in range(-3,4): a=i*math.radians(31); dr=V(math.sin(a),-.10,math.cos(a)*.98+.04).normalized(); tip(V(dr.x*.50,-.04,dr.z*.62),dr,.170,.86 if i%2==0 else .66,EDGE)
        for i in range(-2,3): a=i*math.radians(34); dr=V(math.sin(a)*.8,-.62,math.cos(a)*.6+.42).normalized(); tip(V(dr.x*.52,dr.y*.60,dr.z*.62),dr,.105,.36,EDGE)
    if h==6:                                        # шестерня: зубчатое колесо вместо лица, один глаз
        ball(V(0,.16,.02),1,DARK,(.60,.5,.62)); cyl(V(0,-.42,.04),.66,.26,IRON,(math.pi/2,0,0),64,.03)
        for i in range(12): a=math.tau*i/12; box(V(math.sin(a)*.74,-.42,.04+math.cos(a)*.74),(.24,.24,.27),IRON,(0,a,0),.035)
        for r,t,m in((.55,.045,EDGE),(.36,.055,BRASS)): tor(V(0,-.56,.04),r,t,m,(math.pi/2,0,0))
        cyl(V(0,-.56,.04),.30,.08,DARK,(math.pi/2,0,0),48,.01); tor(V(0,-.62,.04),.215,.045,EDGE,(math.pi/2,0,0)); cyl(V(0,-.62,.04),.135,.06,GLOW,(math.pi/2,0,0),36,0)
        for i in range(8): a=math.tau*(i+.5)/8; ball(V(math.sin(a)*.455,-.56,.04+math.cos(a)*.455),.040,EDGE)
        d=box(V(0,-.42,-.74),(.60,.40,.34),IRON,bev=.05); cut(d,slots([-.18,-.09,0,.09,.18],-.76,.040,.20))
    if h==7:                                        # наковальня на ведре с глазами
        d=lathe([(.02,.42),(.56,.42),(.60,.34),(.57,-.10),(.52,-.50),(.42,-.80)],IRON); cs=[box(V(q*.25,-.6,.12),(.30,.9,.13),DARK,bev=0) for q in(-1,1)]; cut(d,cs+slots([-.20,-.10,0,.10,.20],-.46,.045,.36)); inside()
        for q in(-1,1): box(V(q*.25,-.36,.12),(.32,.03,.07),GLOW,bev=0)
        arch(.95,.62,.66,-.08,EDGE,.035); arch(.95,.655,.69,.30,EDGE,.040); box(V(0,0,.50),(.86,.62,.24),DARK,bev=.05); box(V(-.08,-.02,.80),(1.42,.74,.40),IRON,bev=.05); box(V(-.08,-.02,1.01),(1.36,.68,.03),EDGE,bev=.01); tip(V(.60,-.02,.84),V(1,0,.05),.21,.74,IRON); box(V(-.56,-.05,1.03),(.15,.16,.03),SKIN,bev=0)
        studs(.60,.60,-.62,1)
        for q in(-1,1): ball(V(q*.48,-.42,.36),.045,EDGE)
    if h==8:                                        # якорь на всё лицо
        d=skull(top=.80,chin=.36,wide=.70); cut(d,[box(V(q*.34,-.6,.10),(.34,.9,.13),DARK,bev=0) for q in(-1,1)]); inside()
        for q in(-1,1): box(V(q*.34,-.36,.10),(.36,.03,.07),GLOW,bev=0)
        y=lambda x,z:-(.76*math.sqrt(max(.05,1-(x/.80)**2-(z/1.05)**2))+.05); S_=lambda P,r,m=BRASS:tube([V(x,y(x,z),z) for x,z in P],[(r,r*.8)]*len(P),m,nv=40)
        S_([(0,.74),(0,.4),(0,.1),(0,-.2),(0,-.5),(0,-.66)],.070); S_([(-.34,.40),(0,.42),(.34,.40)],.060); tor(V(0,-.36,.92),.145,.05,BRASS,(1.25,0,0))
        S_([(-.60,-.10),(-.50,-.38),(-.28,-.60),(0,-.70),(.28,-.60),(.50,-.38),(.60,-.10)],.070)
        for q in(-1,1): tip(V(q*.60,y(q*.6,-.16)-.02,-.16),V(-q*.12,-.1,1),.15,.34,BRASS)
        arch(1.3,.715,.715,.21,EDGE,.035)
def ballhead(n):                                    # пять ядер на цепи, как в бою
    c=KB+(V(0,0,.10) if n==2 else V(0,0,0)); R=.60; ring=lambda:tor(c+V(0,0,R+.02),.13,.045,EDGE)
    if n==0: ball(c,R,IRON); band(.10,-.10,(R+.005,)*2,(R+.005,)*2,EDGE,c,thick=.05)
    if n==1:
        ball(c,R*.93,DARK)
        for k in range(8): tor(c,R*.92,.085,IRON,(math.pi/2,0,math.pi*k/8))
    if n==2:
        ball(c,R*.80,IRON)
        for a in range(-60,241,60): d=V(math.cos(math.radians(a)),0,math.sin(math.radians(a))); tip(c+d*R*.70,d,.165,.44 if a!=240 and a!=-60 else .40,EDGE)
        for x,z in((0,.0),(-.42,.42),(.42,.42),(-.42,-.36),(.42,-.36)): d=V(x,-1,z).normalized(); tip(c+d*R*.70,d,.135,.36,EDGE)
    if n==3:                                        # жернов стоит лицом
        cyl(c,R*1.02,.42,IRON,(math.pi/2,0,.16),72,.05); M=Matrix.Rotation(.16,3,'Z')
        for k in range(10): a=math.tau*k/10; o=box(c+M@V(math.sin(a)*.36+math.cos(a)*.06,-.22,math.cos(a)*.36-math.sin(a)*.06),(.045,.05,.40),SKIN,bev=0); o.rotation_euler=(0,a+.3,.16)
        box(c+M@V(0,-.24,0),(.20,.06,.20),SKIN,(0,0,.16),0); tor(c+M@V(0,-.20,0),R*.90,.035,EDGE,(math.pi/2,0,.16))
    if n==4:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2,radius=R*1.02,location=c,rotation=(.3,.2,.4)); o=bpy.context.object; done(o,IRON)
        for f in o.data.polygons: f.use_smooth=False
    ring()
def chest(o):                                       # сундук за победу: дощатый, в железных полосах; o - крышка откинута
    W2,D2,H2=1.55,1.0,1.35
    for k in range(5): box(V(-W2+.31+k*.62,0,H2/2),(.60,D2*2,H2),LEATHER,bev=.03)
    box(V(0,-.02,.10),(W2*2+.10,D2*2+.10,.20),IRON,bev=.03); box(V(0,-.02,H2-.09),(W2*2+.10,D2*2+.10,.18),IRON,bev=.03)
    for x in(-1.28,1.28): box(V(x,-.03,H2/2),(.26,D2*2+.13,H2),IRON,bev=.03); [ball(V(x,-D2-.10,z),.050,EDGE) for z in(.34,.68,1.02)]
    for k in range(9): ball(V(-1.36+k*.34,-D2-.07,.10),.035,EDGE)
    lid=[]; n0=len(made)
    def arc(x0,x1,r,m,t=.07): return sheet(lambda u,v:V(lerp(x0,x1,v),-math.cos(math.pi*u)*r*D2,math.sin(math.pi*u)*r*.86),40,3,m,t)
    for k in range(5): arc(-W2+.02+k*.62,-W2+.60+k*.62,.98,LEATHER)
    for x in(-1.28,1.28): arc(x-.13,x+.13,1.05,IRON,.09); [ball(V(x,-math.cos(a)*1.10,math.sin(a)*.94),.045,EDGE) for a in(.35,.75,1.15,1.6)]
    for q in(-1,1): o2=sheet(lambda u,v:V(q*(W2-.02),-math.cos(math.pi*u)*.97*v,math.sin(math.pi*u)*.83*v),40,4,DARK,.06)
    box(V(0,-D2-.02,.06),(W2*2+.10,.14,.16),IRON,bev=.03); 
    if not o: box(V(0,-D2-.14,-.08),(.52,.12,.62),BRASS,bev=.04); cyl(V(0,-D2-.21,-.12),.095,.05,DARK,(math.pi/2,0,0),24,0); box(V(0,-D2-.21,-.24),(.075,.05,.18),DARK,bev=0)
    bpy.context.view_layer.update(); M=Matrix.Translation(V(0,D2,H2+.03))@Matrix.Rotation(math.radians(-104 if o else 0),4,'X')@Matrix.Translation(V(0,-D2,0))
    for x,_ in made[n0:]: x.matrix_world=M@x.matrix_world
    if o: box(V(0,0,H2-.02),(W2*2-.16,D2*2-.16,.06),SKIN,bev=0); box(V(0,-D2-.10,H2-.42),(.52,.10,.40),BRASS,bev=.04)
    bpy.context.view_layer.update(); T=Matrix.Translation(V(0,0,2.75))@Matrix.Rotation(math.radians(17),4,'X')@Matrix.Rotation(math.radians(-24),4,'Z')@Matrix.Scale(1.12,4)@Matrix.Translation(V(0,0,-.7))
    for x,_ in made: x.matrix_world=T@x.matrix_world
if WHAT in SUIT: body()
elif WHAT.startswith('chest'): chest(WHAT[5]=='1')
elif WHAT=='cloth': fit(made[:])
elif WHAT.startswith('helm'):
    face(int(WHAT[4:])); bpy.context.view_layer.update()
    T=Matrix.Translation(V(0,-.05,5.80))@Matrix.Rotation(math.radians(7),4,'X')@Matrix.Rotation(math.radians(-9),4,'Z')@Matrix.Scale(.94,4)
    for o in list(bpy.data.objects):
        if o.type=='MESH' and o.parent is None: o.matrix_world=T@o.matrix_world
elif WHAT.startswith('ball'): ballhead(int(WHAT[4:]))
bpy.context.view_layer.update()
# ---------- съёмка: свет по глине, глубина, предметы
OUT=OUTD.rstrip('/')+'/'+WHAT; PITCH=math.radians(6); W_,H_=5.2,7.5; mid=V(0,0,3.42)
for l in [x for x in bpy.data.objects if x.type=='LIGHT']: bpy.data.objects.remove(l)
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; bg=w.node_tree.nodes['Background']; bg.inputs[0].default_value=(.085,.080,.095,1); bg.inputs[1].default_value=.55
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=H_; o=bpy.data.objects.new('c',cam); o.location=mid+V(0,-40*math.cos(PITCH),40*math.sin(PITCH)); o.rotation_euler=(math.pi/2-PITCH,0,0); bpy.context.collection.objects.link(o); sc.camera=o
l=bpy.data.lights.new('s','SUN'); l.energy=3.0; l.angle=.03; q=bpy.data.objects.new('s',l); q.rotation_euler=V(.75,.62,-.62).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(q); area((6,2,5),(0,0,3),1.5,160,(1,1,1))
r=sc.render; r.engine='CYCLES'; sc.cycles.samples=12; sc.cycles.use_denoising=True; sc.cycles.max_bounces=2; r.film_transparent=True; r.resolution_x=round(W_*100); r.resolution_y=round(H_*100); r.resolution_percentage=PCT; r.image_settings.color_mode='RGBA'; r.image_settings.color_depth='16'
sc.view_settings.view_transform='Standard'; clay=bpy.data.materials.new('clay'); clay.use_nodes=True; b=clay.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(.8,.8,.8,1); b.inputs['Roughness'].default_value=.42; vl=sc.view_layers[0]; vl.material_override=clay
def shot(s): r.filepath=OUT+s; bpy.ops.render.render(write_still=True)
shot('_c.png'); sc.cycles.samples=1; r.dither_intensity=0; sc.cycles.use_denoising=False; sc.cycles.pixel_filter_type='BOX'; sc.cycles.filter_width=.01; sc.view_settings.view_transform='Raw'
d=bpy.data.materials.new('d'); d.use_nodes=True; t=d.node_tree; t.nodes.clear(); e=t.nodes.new('ShaderNodeEmission'); y=t.nodes.new('ShaderNodeOutputMaterial'); t.links.new(e.outputs[0],y.inputs[0]); g=t.nodes.new('ShaderNodeNewGeometry'); s=t.nodes.new('ShaderNodeSeparateXYZ'); m=t.nodes.new('ShaderNodeMapRange'); m.inputs['From Min'].default_value=2.0; m.inputs['From Max'].default_value=-2.4
t.links.new(g.outputs['Position'],s.inputs[0]); t.links.new(s.outputs[1],m.inputs[0]); t.links.new(m.outputs[0],e.inputs[0]); vl.material_override=d; shot('_d.png'); vl.material_override=None; r.image_settings.color_depth='8'
ROLE={'red':1,'bone':2,'ivory':2,'brass':2,'eye':3,'ember':3,'leather':4,'copper':5,'dark':6,'skin':7}
for i,(o,m) in enumerate(list(made)):
    i=o.get('gid',i); k=(i*37)%251+1; g=(i//251)*20+((i*91)%200)
    if o.data.users>1: o.data=o.data.copy()
    o.data.materials.clear(); o.data.materials.append(em((k/255,g/255,ROLE.get(m.name.split('.')[0],0)*30/255)))
shot('_i.png')
