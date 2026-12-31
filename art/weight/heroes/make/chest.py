# model.py имя поворот выход : персонаж с крупной головой -> _c свет, _d глубина, _i деталь и материал
import bpy, sys, os, math, json, random
from mathutils import Vector as V, Matrix
WHO,OUT=sys.argv[1],sys.argv[2]; TURN=sys.argv[3].split(',')      # model.py кто выход повороты(доли 1/24 круга, как в игре: 0 вправо, 6 вниз; поза через двоеточие: beg1:6)
FAM='ringer' if WHO in('porc','jester','buoy') else WHO
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; made=[]
MATS={}; TORSO=[False]; FORCE=set()      # вещи костюма, снятые при TORSO, гнутся вместе с телом, а не с головой
def add(m,smooth=True,sub=0,bev=0):
    o=bpy.context.object
    if smooth: bpy.ops.object.shade_smooth()
    if bev: b=o.modifiers.new('b','BEVEL'); b.width=bev; b.segments=3
    if sub: s=o.modifiers.new('s','SUBSURF'); s.levels=s.render_levels=sub
    made.append((o,m)); o['b']=int(TORSO[0]); return o
def ball(p,r,m,k=(1,1,1),rot=(0,0,0)):
    if m=='eye': k=(2.0,.5,.34)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48,ring_count=24,location=p,rotation=rot); o=add(m); o.scale=[r*x for x in k]; return o
def box(p,s,m,rot=(0,0,0),bev=.04):
    bpy.ops.mesh.primitive_cube_add(size=1,location=p,rotation=rot); o=bpy.context.object; o.scale=s; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); return add(m,False,0,bev)
def cyl(a,b,r,m,r2=None,n=40,bev=.0):
    a,b=V(a),V(b); d=b-a; bpy.ops.mesh.primitive_cone_add(vertices=n,radius1=r,radius2=r if r2 is None else r2,depth=d.length,location=(a+b)/2); o=bpy.context.object; o.rotation_mode='QUATERNION'; o.rotation_quaternion=V((0,0,1)).rotation_difference(d.normalized()); return add(m,n>12,0,bev)
def tor(p,R,r,m,rot=(0,0,0),k=(1,1,1)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R,minor_radius=r,location=p,rotation=rot,major_segments=56,minor_segments=14); o=add(m); o.scale=k; return o
def lathe(pts,m,k=(1,1),at=(0,0,0),n=56,rot=(0,0,0)):
    vs=[(r*math.cos(t*math.tau/n)*k[0],r*math.sin(t*math.tau/n)*k[1],z) for r,z in pts for t in range(n)]; fs=[(j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i) for j in range(len(pts)-1) for i in range(n)]
    me=bpy.data.meshes.new('l'); me.from_pydata(vs,[],fs); o=bpy.data.objects.new('l',me); bpy.context.collection.objects.link(o); bpy.context.view_layer.objects.active=o; [x.select_set(False) for x in bpy.data.objects]; o.select_set(True); o.location=at; o.rotation_euler=rot; add(m); s=o.modifiers.new('w','SOLIDIFY'); s.thickness=.05; return o
def tube(pts,r,m):
    c=bpy.data.curves.new('c','CURVE'); c.dimensions='3D'; c.bevel_depth=r; c.bevel_resolution=5; s=c.splines.new('NURBS'); s.points.add(len(pts)-1); s.use_endpoint_u=True; s.order_u=3
    for p,q in zip(s.points,pts): p.co=(*q,1)
    o=bpy.data.objects.new('t',c); bpy.context.collection.objects.link(o); [x.select_set(False) for x in bpy.data.objects]; o.select_set(True); bpy.context.view_layer.objects.active=o; bpy.ops.object.convert(target='MESH'); return add(m)
def horn(pts,R,m):
    c=bpy.data.curves.new('c','CURVE'); c.dimensions='3D'; c.bevel_depth=1; c.bevel_resolution=6; s=c.splines.new('NURBS'); s.points.add(len(pts)-1); s.use_endpoint_u=True; s.order_u=3
    for p,q,k in zip(s.points,pts,R): p.co=(*q,1); p.radius=k
    o=bpy.data.objects.new('t',c); bpy.context.collection.objects.link(o); [x.select_set(False) for x in bpy.data.objects]; o.select_set(True); bpy.context.view_layer.objects.active=o; bpy.ops.object.convert(target='MESH'); return add(m)
def sheet(f,m,nu=40,nv=30,th=.05):
    vs=[f(i/(nu-1),j/(nv-1)) for j in range(nv) for i in range(nu)]; fs=[(j*nu+i,j*nu+i+1,(j+1)*nu+i+1,(j+1)*nu+i) for j in range(nv-1) for i in range(nu-1)]
    me=bpy.data.meshes.new('s'); me.from_pydata(vs,[],fs); o=bpy.data.objects.new('s',me); bpy.context.collection.objects.link(o); [x.select_set(False) for x in bpy.data.objects]; o.select_set(True); bpy.context.view_layer.objects.active=o; add(m); s=o.modifiers.new('w','SOLIDIFY'); s.thickness=th; return o
def on(r,az,el,c=(0,0,2.05)): a,e=math.radians(az),math.radians(el); return V(c)+V((math.sin(a)*math.cos(e),-math.cos(a)*math.cos(e),math.sin(e)))*r
def blade(c,n,R,T,m,k=1.32,th=.10,ph=0):     # цельная пила: зуб полого поднимается и круто падает
    q=V((0,0,1)).rotation_difference(V(n).normalized()); P=[]
    for i in range(T):
        for f,rr in((0,1),(.35,1+(k-1)*.45),(.72,k),(.80,k*.985)): t=(i+f)*math.tau/T+ph; P.append(V(c)+q@V((math.cos(t)*R*rr,math.sin(t)*R*rr,0)))
    me=bpy.data.meshes.new('b'); me.from_pydata(P,[],[list(range(len(P)))]); o=bpy.data.objects.new('b',me); bpy.context.collection.objects.link(o); [x.select_set(False) for x in bpy.data.objects]; o.select_set(True); bpy.context.view_layer.objects.active=o; add(m,False); w=o.modifiers.new('w','SOLIDIFY'); w.thickness=th; w.offset=0; return o
# ---- общее коренастое тело: плечи широкие, ноги короткие
def legs(m,boot,step=-.20,r=.19):
    step=dict(beg1=-.46,beg2=.46,udar=-.38,mah=-.30,blok=-.30).get(os.environ.get('POSE'),step)
    for q in(-1,1):
        y=q*step; cyl((q*.27,0,.76),(q*.44,y,.28),r,m,r*.92); ball((q*.46,y-.10,.17),.235,boot,(.92,1.32,.66)); cyl((q*.46,y-.02,.20),(q*.42,y,.44),.20,boot,.215)
def trunk(m,w=.60,d=.46): lathe([(.0,.52),(.46,.52),(.56,.70),(.60,.95),(.62,1.20),(.52,1.42),(.30,1.52)],m,(w/.60,d/.60))
import os
POSE=dict(                                          # локоть и кулак: левая, правая
    stoit=(((-1.02,.04,1.05),(-1.02,-.60,1.00)),((.96,-.46,1.12),(.50,-1.16,1.12))),
    beg1=(((-1.00,-.30,1.08),(-.80,-.98,1.10)),((1.00,.10,1.08),(.86,-.58,1.02))),      # шаг: руки ходят навстречу ногам
    beg2=(((-1.02,.30,1.05),(-1.14,-.20,.98)),((.88,-.62,1.13),(.34,-1.30,1.15))),
    mah=(((-1.04,.02,1.08),(-.86,-.62,1.06)),((.98,-.10,1.20),(.78,-.92,1.30))),         # ядро пошло: рука разгоняется
    derzhit=(((-.96,-.32,1.08),(-.36,-1.06,1.12)),((.96,-.38,1.12),(.30,-1.20,1.18))),
    udar=(((-1.04,.16,1.05),(-1.12,-.44,1.00)),((.84,-.72,1.15),(.38,-1.46,1.15))),
    blok=(((-1.00,-.34,1.08),(-.46,-1.04,1.12)),((1.00,-.34,1.08),(.46,-1.04,1.12))))
FISTS=dict(ringer=('gaunt',)*2,diver=('copper',)*2,clock=('gaunt',)*2,saw=('leather',)*2,convict=('skin',)*2,porc=('porc',)*2,jester=('teal','plum'),buoy=('canvas',)*2)
def arms(m,glove,left=None,right=None,r=.17,g=.25):
    TORSO[0]=True; M2=m if isinstance(m,tuple) else (m,m); G2=glove if isinstance(glove,tuple) else (glove,glove)
    r,g=.17,.25; left,right=POSE[os.environ.get('POSE','stoit')]
    for q,(e,h) in((-1,left),(1,right)):
        m,glove,gaunt=M2[q>0],G2[q>0],FISTS[WHO][q>0]
        s=(q*.56,0,1.30); ball(s,r+.06,m); cyl(s,e,r+.03,m,r); ball(e,r,m); e2,h2=V(e),V(h); cyl(e,h,r,m,r*.95); cyl(e2.lerp(h2,.55),e2.lerp(h2,.9),r*1.28,glove,r*1.4); ball(h,g*.92,gaunt,(1,1.05,.9)); fist(h2,(h2-e2).normalized(),q,g,gaunt); sleeve(V(s),e2,h2,q,r); ell_(s,q)
    TORSO[0]=False
def fist(h,d,q,g,gaunt='gaunt'):
    side=d.cross(V((0,0,1))).normalized() if abs(d.z)<.95 else V((1,0,0)); up=side.cross(d).normalized()
    for i in range(3): c=h+d*g*.62+side*(i-1)*g*.62+up*g*.30; cyl(c-d*g*.5+up*g*.12,c,g*.33,gaunt,g*.33,14); ball(c,g*.35,gaunt)
def ell_(s,q):                                      # плечи у каждого свои
    c=V(s)+V((q*.05,0,.03))
    if WHO=='ringer':                                # наплечник из трёх лам
        for i,(rr,dz) in enumerate(((.25,.03),(.285,-.09),(.30,-.21))): ball(c+V((q*.03*i,0,dz)),rr,'plate',(1.05,1.1,.60),(0,q*.55,0))
    if WHO=='diver':                                 # медный колпак с болтами
        ball(c,.33,'copper',(1.05,1.1,.62),(0,q*.55,0)); tor(c+V((q*.05,0,-.05)),.33,.05,'brass',(0,q*.55,0),(1,1.08,1))
        for t in(-.9,0,.9): ball(c+V((q*.20*math.cos(t),.24*math.sin(t),.12)),.055,'brass')
    if WHO=='clock':                                 # погон-шестерня
        n=V((q*.45,-.05,.90)).normalized(); p=c+V((q*.10,0,.12)); blade(p,n,.30,9,'copper',1.28,.10); cyl(p+n*.03,p+n*.11,.19,'dial',.19); ball(p+n*.12,.07,'dark')
    if WHO=='jester':                                # рукав-фонарь с прорезями
        a,b_=('plum','teal') if q<0 else('teal','plum'); ball(c+V((q*.10,-.02,-.05)),.36,a,(1.05,1.1,.80))
        tor(c+V((q*.22,-.02,-.12)),.30,.05,'gold',(0,q*.9,0))
    if WHO=='buoy': ball(c,.32,'teal',(1.05,1.1,.70),(0,q*.5,0)); tor(c+V((q*.07,0,-.05)),.31,.055,'steel',(0,q*.8,0))
def sleeve(s,e,h,q,r):                              # что надето на руку поверх рукава
    d=(h-e).normalized(); u=(e-s).normalized(); rot=lambda n:V((0,0,1)).rotation_difference(n).to_euler()
    if WHO=='ringer': cyl(e-d*.04,e.lerp(h,.62),r*1.05,'cloth',r*1.75)                                     # широкий рясный рукав
    if WHO=='diver':
        for k in(.35,.7): tor(s.lerp(e,k),r+.05,.045,'canvas',rot(u))
        tor(e.lerp(h,.62),r*1.42,.055,'brass',rot(d))
    if WHO=='clock': cyl(s.lerp(e,.40),s.lerp(e,.78),r+.055,'team',r+.05); cyl(e.lerp(h,.72),e.lerp(h,.88),r*1.35,'dark',r*1.35)
    if WHO=='saw':                                   # голые руки, намотан ремень
        for k in(.12,.34,.56): tor(e.lerp(h,k),r+.02,.06,'team',rot(d))
    if WHO=='convict':                               # кандалы с оборванным звеном
        cyl(e.lerp(h,.52),e.lerp(h,.80),r*1.45,'iron',r*1.45); tor(e.lerp(h,.66)+V((q*.24,0,-.06)),.11,.045,'iron',(math.pi/2,0,.6*q)); tor(e.lerp(h,.66)+V((q*.36,.05,-.14)),.10,.045,'iron',(.4,.5*q,0))
        cyl(s,s.lerp(e,.72),r+.07,'stripe',r+.11)
    if WHO=='porc':
        for k in(.10,.78): tor(e.lerp(h,k),r*1.2,.045,'gold',rot(d))
    if WHO=='jester': cyl(e.lerp(h,.55),e.lerp(h,.72),r*1.1,'gold',r*1.9)
    if WHO=='buoy':
        for k in(.25,.62): cyl(s.lerp(e,k),s.lerp(e,k+.20),r+.045,'steel',r+.04)
        for k in(.08,.40): cyl(e.lerp(h,k),e.lerp(h,k+.17),r+.03,'steel',r+.03)
def rags(m='coat',z=1.40,l=1.05,w=.70,a0=-1.75,a1=1.75):   # рваный плащ вокруг спины и боков
    def f(u,v):
        a=lerp(a0,a1,u)+math.pi; R=lerp(.50,w*1.18,v**.8)+.05*math.sin(u*31)*v; tear=(.20*abs(math.sin(u*19+1))+.13*abs(math.sin(u*47)))*(max(0,v-.78)/.22)
        return (math.sin(a)*R*1.08,-math.cos(a)*R*.92+.05,z-l*v+tear)
    sheet(f,m,90,36,.035)
def cape(m,l=.95,w=.62,z=1.42):
    def f(u,v):
        a=2*u-1; tear=.26*abs(math.sin(u*9.4+.5))*max(0,(v-.72)/.28)
        return (a*lerp(.50,.80,v)+.05*math.sin(v*7),.30+1.12*v-tear-.10*a*a,1.44-.62*v+.07*math.sin(u*12.5)*v)
    sheet(f,m,60,30,.05)
lerp=lambda a,b,t:a+(b-a)*t
def cap2(m,f0,f1,l=.95,hem=0,trim=None,y=1.12):    # накидка от доли f0 до f1 ширины спины; hem - сколько острых концов
    def f(u,v):
        a=2*lerp(f0,f1,u)-1; tear=(.30*abs((u*hem)%1-.5)*2*max(0,(v-.70)/.30)) if hem else .20*abs(math.sin(u*9.4+.5))*max(0,(v-.78)/.22)
        return (a*lerp(.50,.80,v)+.04*math.sin(v*7),.30+y*v-tear-.10*a*a,1.44-.62*v+.07*math.sin(u*12.5)*v)
    sheet(f,m,60,30,.05)
    if trim: tube([V(f(i/24,1))+V((0,.01,.02)) for i in range(25)],.05,trim)
def pelerine():                                     # круглая пелерина с фестонами, край золотой
    def f(u,v):
        a=lerp(-2.45,2.45,u)+math.pi; w=.10*abs(math.sin(u*math.pi*7))*v; R=lerp(.42,.84+w,v); return (math.sin(a)*R*1.05,-math.cos(a)*R*.98+.10*v,1.56-.42*v**1.6)
    sheet(f,'team',120,20,.05); tube([V(f(i/112,1))+V((0,0,.01)) for i in range(113)],.065,'gold')
def petals():                                       # воротник шута: лепестки через один, на концах бубенцы
    for i in range(8):
        t=i*math.tau/8+.39; d=V((math.sin(t),-math.cos(t),0)); w=V((d.y,-d.x,0)); L=.98 if i%2==0 else .84
        def f(u,v): k=(1-v)**.75*.36+.012; p=d*lerp(.34,L,v)+w*(u-.5)*2*k*(1 if v>.02 else .9); return (p.x,p.y,1.60-.36*v*v)
        sheet(f,'team' if i%2==0 else 'plum' if d.x<0 else 'teal',8,14,.05); ball(d*(L+.03)+V((0,0,1.23)),.085,'gold')
def lifebuoy(R=.90,z=1.04,r=.18):                  # круг на поясе: дольки цвета игрока и белые, верёвка вокруг
    for i in range(8):
        a0,a1=i*math.tau/8+.2,(i+1)*math.tau/8+.2; P=[(math.sin(lerp(a0,a1,k/8))*R,-math.cos(lerp(a0,a1,k/8))*R*.95,z) for k in range(9)]; tube(P,r,'team' if i%2==0 else 'steel')
        t=a0; tor((math.sin(t)*R,-math.cos(t)*R*.95,z),r+.015,.035,'wood',(math.pi/2,0,t+math.pi/2))
def scarf(m):
    tor((0,-.02,1.46),.44,.13,m,(0,0,0),(1.05,.95,1))
def diver():
    legs('canvas','lead'); trunk('canvas',.64,.50); arms('canvas','copper')
    for q in(-1,1):
        cyl((q*.27,.52,.72),(q*.27,.52,1.42),.235,'brass'); ball((q*.27,.52,1.42),.235,'brass'); ball((q*.27,.52,.72),.235,'brass'); tor((q*.27,.52,1.22),.24,.035,'iron'); tor((q*.27,.52,.90),.24,.035,'iron')
    lathe([(.86,1.22),(.80,1.36),(.62,1.46),(.50,1.50)],'copper',(1,.80)); tor((0,0,1.24),.87,.085,'team',(0,0,0),(1,.82,1))
    for a in range(-80,81,32): t=math.radians(a); ball((math.sin(t)*.74,-math.cos(t)*.60,1.39),.055,'brass')
    c=(0,-.02,2.10); ball(c,.80,'copper',(1,1,.98)); tor((0,-.02,1.50),.56,.06,'copper')
    for az,el,R in((0,8,.44),):
        n=on(1,az,el,(0,0,0)); p=V(c)+n*.70; cyl(p,p+n*.15,R+.085,'brass' if R>.3 else 'iron',R+.05); cyl(p+n*.10,p+n*.165,R*.96,'glass',R*.92)
        for i in range(8 if R>.3 else 6):
            q=V((0,0,1)).rotation_difference(n); t=i*math.tau/(8 if R>.3 else 6); ball(p+n*.13+q@V((math.cos(t)*(R+.035),math.sin(t)*(R+.035),0)),.032,'iron')
        if R>.3:
            q=V((0,0,1)).rotation_difference(n)
            for k in(0,): cyl(p+n*.20+q@V((k,-R,0)),p+n*.20+q@V((k,R,0)),.05,'brass'); cyl(p+n*.20+q@V((-R,k,0)),p+n*.20+q@V((R,k,0)),.05,'brass')
    for q in(-1,1): ball(V(c)+on(1,0,8,(0,0,0))*.90+V((q*.17,0,.15)),.058,'eye')
    cyl((0,.10,2.84),(0,.12,2.98),.20,'iron',.15); tor((0,.12,3.0),.17,.045,'brass'); tor((0,-.02,2.12),.80,.04,'copper',(0,math.pi/2,0))
    for q in(-1,1): tube([(q*.27,.62,1.62),(q*.38,.92,1.95),(q*.42,.86,2.35),(q*.34,.58,2.42)],.075,'rubber')
    box((0,-.48,.80),(.62,.09,.16),'team',bev=.03); box((0,-.54,.80),(.22,.07,.22),'brass'); 
import os
def ringer():                                       # звонарь и его скины: голова та же порода, а одеты по-разному
    TORSO[0]=True
    for q in(-1,1): ball((q*.28,-.42,.12),.21,dict(jester='plum' if q<0 else 'teal',porc='porc',buoy='wood').get(WHO,'boot'),(.95,1.35,.6))
    G=[(.76,.10),(.70,.45),(.60,.85),(.60,1.20),(.46,1.46)]
    if WHO=='ringer':                                # ряса, верёвка через плечо и моток на поясе
        lathe(G,'cloth',(1,.86)); arms('cloth','skin'); TORSO[0]=True; scarf('team'); cape('team',.98,.60)
        for dz in(0,.10): tube([(-.50,.10,1.46+dz*.3),(-.40,-.34,1.40+dz),(.0,-.56,1.10+dz),(.42,-.46,.82+dz)],.055,'wood')
        for k in range(3): tor((.56,-.18,.74+k*.07),.20,.05,'wood',(math.pi/2,0,.9))
    if WHO=='porc':                                  # белый камзол куклы, золотой шов, круглая пелерина
        lathe([(.86,.10),(.80,.40),(.62,.80),(.56,1.20),(.46,1.46)],'porc',(1,.86)); tor((0,0,.14),.85,.05,'gold',(0,0,0),(1,.86,1)); arms('porc','gold'); TORSO[0]=True; pelerine()
        for z in(.55,.80,1.05): ball((0,-.62+.10*(z-.55),z),.06,'gold')
        [ball((math.sin(i*math.tau/14)*.60,-math.cos(i*math.tau/14)*.56-.02,1.58),.17,'porc',(1,1,.6)) for i in range(14)]
    if WHO=='jester':                                # пополам: слива и бирюза, лепестки с бубенцами
        lathe(G,'plum',(1,.86)); lathe([(x+.012,z) for x,z in G],'teal',(1,.86)); o=made[-1][0]; me=o.data
        import bmesh; bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.calc_center_median().x<0],context='FACES'); bm.to_mesh(me); bm.free()
        arms(('plum','teal'),('gold','gold')); TORSO[0]=True; cap2('team',.06,.94,.9,4,None,.95); petals()
    if WHO=='buoy':                                  # клеёнка, тельняшка на рукавах, спасательный круг
        lathe(G,'teal',(1,.86)); arms('teal','steel'); TORSO[0]=True; lifebuoy(); cap2('team',.16,.84,.9,0,'steel',.80)
        tor((0,-.02,1.50),.44,.10,'canvas')
    TORSO[0]=False
    dict(ringer=h_bell,porc=h_porc,jester=h_jester,buoy=h_buoy)[WHO]()
BELL=[(.97,1.42),(.985,1.50),(.88,1.62),(.76,1.84),(.70,2.12),(.66,2.38),(.55,2.58),(.32,2.72),(.0,2.76)]
def face(r=.765,z0=2.15,z1=1.79,y=-.775):
    def slit(u,v): a=lerp(-.60,.60,u); return (math.sin(a)*r,-math.cos(a)*r,lerp(z0,z1,v)+.04*math.cos(a*3))
    sheet(slit,'dark',30,6,.05)
    for q in(-1,1): ball((q*.24,y,(z0+z1)/2),.115,'eye')
def h_bell():
    lathe([(.97,1.42),(.985,1.50),(.88,1.62),(.76,1.84),(.70,2.12),(.66,2.38),(.55,2.58),(.32,2.72),(.0,2.76)],'bronze')
    tor((0,0,1.46),.965,.055,'brass'); tor((0,0,1.70),.835,.03,'brass'); tor((0,0,2.34),.68,.035,'brass'); tor((0,0,2.43),.655,.022,'brass')
    tor((0,0,2.90),.21,.085,'iron',(math.pi/2,0,0)); cyl((0,0,2.70),(0,0,2.80),.26,'brass',.20); tube([(math.sin(math.radians(g))*R,-math.cos(math.radians(g))*R,z) for g,z,R in((36,1.52,.98),(52,1.72,.83),(40,1.92,.755),(54,2.12,.715),(43,2.32,.69),(52,2.50,.62))],.035,'dark')
    def slit(u,v): a=lerp(-.60,.60,u); r=.765; return (math.sin(a)*r,-math.cos(a)*r,lerp(2.15,1.79,v)+.04*math.cos(a*3))
    sheet(slit,'dark',30,6,.05)
    for q in(-1,1): ball((q*.24,-.775,1.97),.115,'eye')
    for i in range(7): t=math.radians(-150+i*50); 
def h_porc():                                       # Фарфор: белый колокол, склеенный золотом, край отколот
    lathe(BELL,'porc'); tor((0,0,1.70),.835,.035,'gold'); tor((0,0,2.40),.665,.035,'gold'); tor((0,0,2.90),.21,.085,'gold',(math.pi/2,0,0)); cyl((0,0,2.70),(0,0,2.80),.26,'gold',.20)
    R_=lambda z:next(x+(y-x)*(z-a)/(b-a) for (x,a),(y,b) in zip(BELL,BELL[1:]) if a<=z<=b)
    for P in(((58,1.50),(44,1.66),(62,1.86),(48,2.08),(70,2.30),(52,2.50),(60,2.66)),((62,1.86),(88,1.98),(110,1.80),(128,1.90)),((-70,1.50),(-84,1.72),(-66,1.92),(-80,2.16),(-58,2.36)),((-66,1.92),(-46,1.80),(-40,1.62)),((160,1.50),(172,1.80),(150,2.10),(176,2.36),(160,2.60))):
        tube([(math.sin(math.radians(g))*(R_(z)+.035),-math.cos(math.radians(g))*(R_(z)+.035),z) for g,z in P],.04,'gold')
    face()
def h_jester():                                     # Шут: бубенец в колпаке, на концах бубенцы
    ball((0,0,2.02),.78,'gold',(1,1,.94)); tor((0,0,2.40),.665,.10,'steel')
    for az,m,k in((-84,'plum',1),(84,'teal',1),(180,'plum',.8)):
        t=math.radians(az); d=V((math.sin(t),-math.cos(t),0)); pts=[V((0,.06,2.60))+d*.06,V((0,.06,3.02))+d*.42,V((0,.02,3.00))+d*.98*k,V((0,-.02,2.52))+d*1.34*k]
        horn([pts[0]-d*.1+V((0,0,-.2))]+pts,(.40,.42,.34,.22,.09),m)
        e=pts[-1]+V((0,-.02,-.10)); ball(e,.27,'gold'); tor(e,.265,.035,'dark'); ball(e+V((0,-.10,.20)),.07,'dark')
    ball((0,.05,2.48),.60,'plum',(1,1,.60)); face(.80,2.12,1.74,-.81)
def h_buoy():                                       # Буй: полосатый конус, сверху фонарь в клетке
    P=[(.80,1.52),(.80,1.72),(.72,1.98),(.58,2.24),(.46,2.46),(.34,2.62)]; tor((0,0,1.50),.86,.17,'coat')
    for (a,b),m in zip(zip(P,P[1:]),('teal','steel','teal','steel','teal')): lathe([a,b],m)
    for i in range(6): t=i*math.tau/6+.3; ball((math.sin(t)*.92,-math.cos(t)*.92,1.58),.10,'steel',(1,1,.8))
    cyl((0,0,2.60),(0,0,2.70),.40,'iron'); ball((0,0,2.92),.24,'eye_') 
    for i in range(4): t=i*math.tau/4+.78; tube([(math.sin(t)*.36,math.cos(t)*.36,2.66),(math.sin(t)*.36,math.cos(t)*.36,3.00),(0,0,3.24)],.05,'iron')
    face(.80,2.08,1.74,-.79)
def clock():
    legs('trouser','boot'); trunk('vest',.60,.46); arms('shirt','shirt'); box((0,-.44,1.02),(.10,.08,.72),'brass',bev=.03); tube([(.06,-.50,.92),(.24,-.56,.78),(.42,-.44,.94)],.03,'brass')
    cap2('team',0,.46,.9,0,'brass',1.05); cap2('team',.54,1,.9,0,'brass',1.05); scarf('team')      # фрак: два хвоста, между ними ключ завода
    TORSO[0]=True; lathe([(.60,.62),(.63,.95),(.60,1.30)],'leather',(1,.78)); TORSO[0]=False
    c=V((0,-.02,2.16)); cyl(c+V((0,.36,0)),c+V((0,-.34,0)),.80,'brass',.80,64,.05); tor(c+V((0,-.34,0)),.76,.075,'copper',(math.pi/2,0,0)); cyl(c+V((0,-.30,0)),c+V((0,-.37,0)),.70,'dial',.70,64)
    for i in range(12):
        t=i*math.tau/12; p=c+V((math.sin(t)*.84,.02,math.cos(t)*.84)); box(p,(.21,.44,.19),'iron',(0,t,0),.03); p=c+V((math.sin(t)*.57,-.385,math.cos(t)*.57)); box(p,(.055 if i%3 else .085,.04,.13 if i%3 else .19),'dark',(0,t,0),.0)
    for a,l,w in((-52,.36,.10),(38,.50,.07)): t=math.radians(a); box(c+V((math.sin(t)*l*.42,-.42,math.cos(t)*l*.42)),(w,.04,l),'dark',(0,t,0),.0)
    tube([c+V(p) for p in((.62,-.40,-.34),(.34,-.40,-.22),(.30,-.40,-.42),(.10,-.40,-.30))],.022,'dark')
    ball(c+V((0,-.43,0)),.10,'copper'); ball(c+V((0,.36,0)),.52,'copper',(1,.45,1)); box(c+V((0,.62,0)),(.10,.10,.46),'iron'); box(c+V((0,.72,.0)),(.44,.09,.18),'iron')
    for q in(-1,1): ball(c+V((q*.36,.0,.86)),.25,'copper',(1,1,.8)); ball(c+V((q*.36,0,1.06)),.06,'iron')
def convict():
    legs('stripe','boot'); lathe([(.0,.52),(.46,.52),(.58,.70),(.62,.95),(.62,1.20),(.5,1.42)],'stripe',(1,.8)); arms('skin','skin',r=.18,g=.25)
    box((0,-.02,1.50),(1.70,.98,.19),'wood',bev=.05)
    for q in(-1,1): box((q*.72,-.02,1.50),(.12,1.03,.24),'iron'); 
    for q in(-1,1): box((q*.40,-.36,1.50),(.36,.22,.205),'team',bev=.02); box((q*.40,.34,1.50),(.36,.22,.205),'team',bev=.02)
    box((0,-.55,1.50),(.30,.08,.25),'iron'); ball((0,-.60,1.50),.06,'dark')
    k8=dict(n=8,rot=(0,0,math.pi/8))
    lathe([(.70,1.56),(.76,1.90),(.76,2.36),(.60,2.70),(.0,2.74)],'steel',**k8); made[-1][0].data.shade_flat(); lathe([(.80,2.32),(.80,2.46)],'iron',**k8)
    box((0,-.70,2.08),(.78,.14,.34),'dark',bev=.0)
    for q in(-1,1): ball((q*.21,-.80,2.08),.11,'eye'); box((q*.13,-.74,1.74),(.06,.10,.16),'dark',bev=0)
    box((0,0,2.75),(1.24,.17,.07),'iron',bev=.02); box((0,0,2.76),(.17,1.24,.07),'iron',bev=.02); cyl((0,0,2.76),(0,0,2.86),.17,'iron',.13)
    for q in(-1,1): ball((q*.48,0,2.80),.055,'dark'); ball((0,q*.48,2.80),.055,'dark'); ball((q*.52,.28,1.60),.05,'dark')
    for i in range(8): t=i*math.tau/8; ball((math.cos(t)*.82,math.sin(t)*.82,2.37),.05,'dark')
    box((0,-.44,.70),(.74,.10,.17),'team',bev=.03); cap2('team',.08,.92,.8,0,None,.86); TORSO[0]=True; box((0,.94,1.12),(.62,.05,.16),'stripe',(-.5,0,0),.02); TORSO[0]=False
def saw():
    legs('trouser','boot'); trunk('leather',.66,.50); arms('skin','skin'); cap2('team',.0,.60,.95,0,None,1.15); tube([(-.62,-.05,1.36),(-.10,-.46,1.32),(.40,-.42,.90)],.10,'team'); tube([(.50,.0,1.42),(.30,.44,1.25),(-.20,.52,.95)],.07,'leather'); box((0,-.50,.94),(.66,.08,.72),'leather',bev=.05); box((0,-.50,.72),(1.0,.12,.13),'iron')
    for q in(-1,1):
        c=V((q*.74,.0,1.50)); n=V((q*.62,-.18,.80)).normalized(); R=V((0,0,1)).rotation_difference(n); blade(c,n,.37,9,'iron',1.34,.09); cyl(c+n*.02,c+n*.12,.18,'copper',.14)
        for i in range(4): t=i*math.tau/4+.4; p=R@V((math.cos(t)*.30,math.sin(t)*.30,0)); cyl(c+p,c+p+n*.065,.07,'dark',.07,16)
    ball((0,.0,2.12),.70,'mask',(1,1,1.02)); tor((0,0,2.12),.70,.05,'hood',(math.radians(78),0,0)); lathe([(.60,1.42),(.70,1.62),(.72,1.90)],'hood')
    def mask(u,v): a=lerp(-1.0,1.0,u); r=.76-.10*v; return (math.sin(a)*r,-math.cos(a)*(r+.05),lerp(2.44,1.54,v)+.10*abs(a)*v)
    sheet(mask,'mask',24,10,.08)
    def eye(u,v): a=lerp(-.62,.62,u); r=.835; return (math.sin(a)*(r-.03),-math.cos(a)*(r+.02),lerp(2.24,2.02,v)-.05*abs(a))
    sheet(eye,'dark',24,4,.04)
    for q in(-1,1): ball((q*.25,-.855,2.12),.06,'eye')
    blade((0,.10,2.46),(1,0,0),.62,11,'copper',1.30,.24)
# ---- ядра
C0=V((0,0,.85))
def eyelet(y,z=.85): box((0,y-.05,z),(.34,.20,.26),'iron',bev=.05); tor((0,y+.13,z),.15,.06,'iron')
def port(p,n,R,rim='brass'):
    n=V(n).normalized(); p=V(p); cyl(p-n*.06,p+n*.06,R+.09,rim,R+.06); cyl(p,p+n*.075,R,'heat',R)
def b_mine():
    ball(C0,.68,'iron'); tor(C0,.685,.075,'copper',(0,math.pi/2,0)); tor(C0,.685,.045,'dark')
    for az,el in[(a+22.5,4) for a in range(0,360,45) if a not in(135,180)]+[(a+45,44) for a in range(0,360,90)]:
        p=on(.62,az,el,C0); n=(p-C0).normalized(); cyl(p,p+n*.12,.19,'iron',.17); cyl(p+n*.10,p+n*.27,.125,'brass',.10); ball(p+n*.28,.105,'copper')
    port(on(.73,0,78,C0),on(1,0,78,(0,0,0)),.25); eyelet(.72); tie(V(C0)+V((0,.62,.08)),.25,(math.radians(80),0,0))
def b_bell():
    M=Matrix.Rotation(math.radians(58),3,'X'); at=lambda x,y,z:C0+M@V((x,y,z)); e=(math.radians(58),0,0)
    lathe([(.0,-.66),(.30,-.64),(.46,-.48),(.51,-.10),(.57,.20),(.70,.44),(.80,.54)],'bronze',(1,1),C0,56,e)
    tor(at(0,0,.54),.79,.075,'brass',e); tor(at(0,0,.12),.565,.045,'brass',e); tor(at(0,0,-.34),.50,.04,'brass',e)
    cyl(at(0,0,.36),at(0,0,.40),.66,'heat',.70); cyl(at(0,0,.38),at(0,.10,.62),.07,'iron',.09); ball(at(0,.12,.68),.21,'iron')
    eyelet(.70,.62); tie(at(0,0,-.50),.42,e)
def tie(p,R,rot=(0,0,0)): tor(p,R,.075,'team',rot)         # лента цвета игрока у петли ядра
def b_porc():
    M=Matrix.Rotation(math.radians(58),3,'X'); at=lambda x,y,z:C0+M@V((x,y,z)); e=(math.radians(58),0,0)
    lathe([(.0,-.66),(.30,-.64),(.46,-.48),(.51,-.10),(.57,.20),(.70,.44),(.80,.54)],'porc',(1,1),C0,56,e); tor(at(0,0,.54),.79,.07,'porc',e); tor(at(0,0,.12),.565,.04,'gold',e); tor(at(0,0,-.34),.50,.04,'gold',e)
    for P in(((20,.54),(34,.36),(12,.16),(30,-.10),(16,-.34)),((150,.54),(164,.30),(140,.10),(158,-.2)),((-70,.54),(-56,.32),(-78,.12))): tube([at(math.sin(math.radians(g))*(.62+.42*max(0,z)),-math.cos(math.radians(g))*(.62+.42*max(0,z)),z) for g,z in P],.035,'gold')
    cyl(at(0,0,.36),at(0,0,.40),.66,'heat',.70); cyl(at(0,0,.38),at(0,.10,.62),.07,'gold',.09); ball(at(0,.12,.68),.21,'gold'); eyelet(.70,.62); tie(at(0,0,-.50),.42,e)
def b_jester():
    ball(C0,.70,'gold'); tor(C0,.71,.07,'iron',(math.radians(-24),0,0)); tie(V(C0)+V((0,.60,.10)),.26,(math.radians(80),0,0))
    for a in(0,math.pi/2):                            # прорезь бубенца крестом: в ней горит заряд
        n=V((0,-.20,1)).normalized(); q=V((0,0,1)).rotation_difference(n); u=q@V((math.cos(a),math.sin(a),0))
        tube([V(C0)+(n*math.cos(t)+u*math.sin(t))*.695 for t in[-.62+k*.155 for k in range(9)]],.085,'heat')
        for k in(-1,1): ball(V(C0)+(n*math.cos(.66)+u*k*math.sin(.66))*.67,.15,'heat')
    eyelet(.72)
def b_buoy():
    for z0,z1,m in((-.66,-.36,'teal'),(-.36,-.08,'steel'),(-.08,.20,'teal'),(.20,.46,'steel')):
        P=[(math.sqrt(max(0,.49-z*z)),z) for z in[lerp(z0,z1,k/5) for k in range(6)]]; lathe(P,m,(1,1),C0,56,(math.radians(-14),0,0))
    M=Matrix.Rotation(math.radians(14),3,'X'); at=lambda x,y,z:C0+M@V((x,y,z)); e=(math.radians(14),0,0); tor(at(0,0,-.06),.70,.13,'coat',e); cyl(at(0,0,.44),at(0,0,.52),.40,'iron',.40); cyl(at(0,0,.50),at(0,0,.56),.30,'heat',.30)
    for a in(0,math.pi/2): tube([at(math.cos(a)*.36,math.sin(a)*.36,.52),at(0,0,.78),at(-math.cos(a)*.36,-math.sin(a)*.36,.52)],.05,'iron')
    tie(V(C0)+V((0,.66,-.02)),.24,(math.radians(80),0,0)); eyelet(.76)
def b_clock():
    n=V((0,-.22,1)).normalized(); R=V((0,0,1)).rotation_difference(n); at=lambda x,y,z:C0+R@V((x,y,z)); cyl(at(0,0,-.26),at(0,0,.20),.62,'copper',.62,56,.05); q=R.to_euler()
    for i in range(12):
        t=i*math.tau/12; o=box(at(math.sin(t)*.66,math.cos(t)*.66,-.02),(.20,.22,.30),'iron',(0,0,0),.03); o.rotation_mode='QUATERNION'; o.rotation_quaternion=R@Matrix.Rotation(-t,3,'Z').to_quaternion()
    tor(at(0,0,.20),.57,.07,'copper',q); cyl(at(0,0,.18),at(0,0,.22),.53,'dial',.53)
    for i in range(12):
        t=i*math.tau/12; o=box(at(math.sin(t)*.44,math.cos(t)*.44,.225),(.05 if i%3 else .085,.09 if i%3 else .15,.02),'dark',(0,0,0),0); o.rotation_mode='QUATERNION'; o.rotation_quaternion=R@Matrix.Rotation(-t,3,'Z').to_quaternion()
    for a,l,w in((-58,.28,.09),(28,.40,.06)): t=math.radians(a); o=box(at(math.sin(t)*l*.45,math.cos(t)*l*.45,.245),(w,l,.02),'dark',(0,0,0),0); o.rotation_mode='QUATERNION'; o.rotation_quaternion=R@Matrix.Rotation(-t,3,'Z').to_quaternion()
    port(at(0,-.22,.23),n,.17,'copper'); ball(at(0,0,.25),.07,'copper'); eyelet(.74); box((0,.60,.90),(.34,.10,.34),'team',bev=.03)
def b_convict():
    ball(C0,.70,'lead'); 
    for z in(0,math.pi/2): lathe([(.735,-.12),(.75,0),(.735,.12)],'steel',(1,1),C0,56,(math.pi/2,0,z))
    for az in range(0,360,90):
        for el in(12,40): ball(on(.76,az,el,C0),.06,'dark')
    box((0,0,1.60),(.70,.70,.14),'copper',(0,0,math.pi/4),.04); port((0,0,1.68),(0,-.1,1),.21); eyelet(.70); tie(V(C0)+V((0,.60,.08)),.25,(math.radians(80),0,0))
def b_saw():
    n=V((0,-.10,1)).normalized(); R=V((0,0,1)).rotation_difference(n); at=lambda x,y,z:C0+R@V((x,y,z)); blade(C0,n,.62,10,'steel',1.36,.12)
    for i in range(5): t=i*math.tau/5+.3; cyl(at(math.cos(t)*.41,math.sin(t)*.41,.0),at(math.cos(t)*.41,math.sin(t)*.41,.09),.12,'heat',.12)
    ball(at(0,0,.05),.27,'copper',(1,1,.9)); ball(at(0,0,.30),.09,'iron'); tor(at(0,0,.06),.27,.05,'iron',R.to_euler()); eyelet(.62,.80); box((0,.56,.86),(.32,.12,.30),'team',bev=.03)
# ---- сундук за победу и гиря
def girya(p,k,m='gold',rot=(0,0,0),dark='dark'):    # гиря: шар с плоским дном и дужка
    n=len(made); lathe([(.0,.0),(.34,.0)]+[(.52*math.cos(math.radians(t)),.40+.44*math.sin(math.radians(t))) for t in range(-50,91,10)],m,(1,1)); tube([(-.30,0,.60),(-.36,0,.92),(-.20,0,1.16),(.20,0,1.16),(.36,0,.92),(.30,0,.60)],.10,m); cyl((0,-.44,.36),(0,-.53,.36),.22,dark,.20)
    M=Matrix.Translation(V(p))@__import__('mathutils').Euler(rot).to_matrix().to_4x4()@Matrix.Scale(k,4)
    for o,_ in made[n:]: bpy.context.view_layer.update(); o.matrix_world=M@o.matrix_world
def links(P,r=.13,t=.045,m='steel'):               # цепь по точкам, звенья через одно повёрнуты
    for i,(a,b) in enumerate(zip(P,P[1:])):
        a,b=V(a),V(b); d=(b-a).normalized(); o=tor((a+b)/2,r,t,m); q=V((1,0,0)).rotation_difference(d)@Matrix.Rotation(math.radians(20 if i%2 else 82),3,'X').to_quaternion(); o.rotation_mode='QUATERNION'; o.rotation_quaternion=q; o.scale=(1.25,.80,1)
LX,LY,LZ=1.12,.70,.86                                # половины ларя и высота стенки
def shell():
    box((0,0,LZ/2+.10),(LX*2,LY*2,LZ),'lead',bev=.05)
    for q in(-1,1):
        for w in(-1,1): box((q*LX,w*LY,LZ/2+.08),(.20,.20,LZ+.10),'iron',bev=.03); box((q*(LX-.02),w*(LY-.02),.06),(.34,.34,.18),'copper',bev=.04)
        box((q*.62,-LY-.02,LZ/2+.10),(.24,.09,LZ),'copper',bev=.02); box((q*.62,LY+.02,LZ/2+.10),(.24,.09,LZ),'copper',bev=.02)
        for z in(.26,.52,.78): ball((q*.62,-LY-.08,z),.05,'steel')
        tor((q*(LX+.10),0,.62),.20,.05,'iron',(0,math.pi/2,0))
    box((0,-LY-.03,.20),(LX*2,.06,.12),'iron',bev=.02); box((0,-LY-.03,LZ+.04),(LX*2+.10,.10,.13),'iron',bev=.02)
def lid(M):                                         # гранёная крышка: пять плоскостей, ленты и заклёпки
    n=len(made); A=[math.radians(x) for x in(0,38,72,108,142,180)]; R=LY+.05
    P=[(math.cos(a)*R,math.sin(a)*R*.86) for a in A]
    for (y0,z0),(y1,z1) in zip(P,P[1:]):
        L=math.hypot(y1-y0,z1-z0); t=math.atan2(z1-z0,y1-y0)
        box((0,(y0+y1)/2,(z0+z1)/2),(LX*2+.06,L+.03,.10),'lead',(t,0,0),.02)
        for q in(-1,1): box((q*.62,(y0+y1)/2,(z0+z1)/2+.0),(.26,L+.06,.19),'copper',(t,0,0),.02); box((q*(LX+.0),(y0+y1)/2,(z0+z1)/2),(.16,L+.06,.20),'iron',(t,0,0),.02)
    for q in(-1,1):
        lathe([(.0,0),(R*.93,0)],'lead',(1,.86),(q*LX,0,0),40,(math.pi/2,0,math.pi/2))
        for y,z in P[1:-1]: ball((q*.62,y*1.12,z*1.12),.055,'steel')
    box((0,-R-.02,.06),(.40,.10,.26),'iron',bev=.03)
    bpy.context.view_layer.update()
    for o,_ in made[n:]: o.matrix_world=M@o.matrix_world
def c_shut():
    shell(); lid(Matrix.Translation((0,0,LZ+.12)))
    arc=[(-1.0+2.0*k/9,-LY-.17-.02*math.sin(k),LZ*.98-.42*math.sin(math.pi*k/9)) for k in range(10)]; links(arc)
    girya((0,-LY-.42,.02),.62,'gold'); tor((0,-LY-.24,.80),.15,.05,'steel',(0,math.pi/2,0))
def c_open():
    shell(); lid(Matrix.Translation((0,LY+.02,LZ+.10))@Matrix.Rotation(math.radians(-104),4,'X')@Matrix.Translation((0,-LY-.02,0)))
    box((0,0,LZ+.10),(LX*2-.22,LY*2-.22,.06),'heat',bev=0)
    for p,k,r_ in(((-.55,-.05,LZ-.10),.62,(.1,-.35,.3)),((.30,.12,LZ-.02),.66,(-.1,.25,-.4)),((-.12,-.22,LZ-.14),.56,(.25,.1,.1)),((.74,-.14,LZ-.16),.50,(.1,.5,.2)),((-.86,.20,LZ-.12),.46,(0,-.3,0))): girya(p,k,'gold',r_)
    links([(-1.25+.21*k,-LY-.42-.10*math.sin(k*1.3),.08) for k in range(5)]); links([(.52+.21*k,-LY-.50+.08*math.sin(k*1.7),.08) for k in range(4)]); girya((1.52,-LY-.30,.0),.52,'gold',(0,0,.5))
def c_coin(): girya((0,0,.55),1.35,'gold')
globals()[WHO]()
root=bpy.data.objects.new('root',None); bpy.context.collection.objects.link(root); bpy.context.view_layer.update()
names=sorted({m for _,m in made})
def em(c):
    m=bpy.data.materials.new('e'); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); e=t.nodes.new('ShaderNodeEmission'); y=t.nodes.new('ShaderNodeOutputMaterial'); e.inputs[0].default_value=(*c,1); t.links.new(e.outputs[0],y.inputs[0]); return m
for i,(o,m) in enumerate(made):
    o.data.materials.clear(); o.data.materials.append(em((((i*37)%251+1)/255,(i//251)/255,(names.index(m)*8+4)/255))); o.parent=root
W=float(os.environ.get('W','4.4')); TH=math.radians(float(__import__('os').environ.get('EL','74'))); D=30; ZM=float(os.environ.get('ZM','1.55'))
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=W; co=bpy.data.objects.new('c',cam); co.location=(0,-D*math.cos(TH),ZM+D*math.sin(TH)); co.rotation_euler=(math.pi/2-TH,0,0); bpy.context.collection.objects.link(co); sc.camera=co
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(1,1,1,1); w.node_tree.nodes['Background'].inputs[1].default_value=.11
l=bpy.data.lights.new('s','SUN'); l.energy=3.3; l.angle=.05; l.use_shadow=False; s=bpy.data.objects.new('s',l); s.rotation_euler=V((.70,.46,-.58)).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(s)
l2=bpy.data.lights.new('s2','SUN'); l2.energy=.9; l2.angle=.05; l2.use_shadow=False; s2=bpy.data.objects.new('s2',l2); s2.rotation_euler=V((-.92,-.25,-.30)).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(s2)
r=sc.render; r.engine='CYCLES'; sc.cycles.max_bounces=2; r.film_transparent=True; r.resolution_x=r.resolution_y=int(os.environ.get('RES','704')); r.image_settings.color_mode='RGBA'
clay=bpy.data.materials.new('clay'); clay.use_nodes=True; b=clay.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(.8,.8,.8,1); b.inputs['Roughness'].default_value=.5
dm=bpy.data.materials.new('d'); dm.use_nodes=True; t=dm.node_tree; t.nodes.clear(); e=t.nodes.new('ShaderNodeEmission'); y=t.nodes.new('ShaderNodeOutputMaterial'); g=t.nodes.new('ShaderNodeCameraData'); mr=t.nodes.new('ShaderNodeMapRange'); mr.inputs['From Min'].default_value=D+3; mr.inputs['From Max'].default_value=D-3; t.links.new(g.outputs['View Z Depth'],mr.inputs[0]); t.links.new(mr.outputs[0],e.inputs[0]); t.links.new(e.outputs[0],y.inputs[0])
def go(n,ov,spp,dn,view): sc.view_layers[0].material_override=ov; sc.cycles.samples=spp; sc.cycles.use_denoising=dn; r.dither_intensity=0; sc.cycles.pixel_filter_type='BLACKMAN_HARRIS' if dn else 'BOX'; sc.cycles.filter_width=1.5 if dn else .01; sc.view_settings.view_transform=view; r.filepath=OUT+n; bpy.ops.render.render(write_still=True)
BASE=OUT; SPP=int(os.environ.get('SPP','8'))
for k in map(int,TURN):                                       # одна сборка модели, много поворотов
    d=k*15.0; root.rotation_euler=(0,0,math.radians(90-d if WHO[:2]!='b_' else math.degrees(math.atan2(-math.cos(math.radians(d)),-math.sin(math.radians(d)))))); OUT='%s_%d'%(BASE,k)
    go('_c.png',clay,SPP,True,'Standard'); l.use_shadow=True; go('_s.png',clay,SPP,True,'Standard'); l.use_shadow=False; go('_d.png',dm,1,False,'Raw'); go('_i.png',None,1,False,'Raw'); json.dump(names,open(OUT+'.json','w'))
