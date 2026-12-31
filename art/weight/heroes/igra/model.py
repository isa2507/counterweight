# model.py имя поворот выход : персонаж с крупной головой -> _c свет, _d глубина, _i деталь и материал
import bpy, sys, math, json, random
from mathutils import Vector as V, Matrix
WHO,OUT=sys.argv[1],sys.argv[2]; TURNS=[int(x) for x in sys.argv[3].split(',')]      # model.py кто выход повороты(доли 1/32 круга, как в игре: 0 вправо, 8 вниз)
FAM='ringer' if WHO in('porc','jester','buoy') else WHO
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; made=[]
MATS={}
def add(m,smooth=True,sub=0,bev=0):
    o=bpy.context.object
    if smooth: bpy.ops.object.shade_smooth()
    if bev: b=o.modifiers.new('b','BEVEL'); b.width=bev; b.segments=3
    if sub: s=o.modifiers.new('s','SUBSURF'); s.levels=s.render_levels=sub
    made.append((o,m)); return o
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
    for q in(-1,1):
        y=q*step; cyl((q*.27,0,.76),(q*.44,y,.28),r,m,r*.92); ball((q*.46,y-.10,.17),.235,boot,(.92,1.32,.66)); cyl((q*.46,y-.02,.20),(q*.42,y,.44),.20,boot,.215)
def trunk(m,w=.60,d=.46): lathe([(.0,.52),(.46,.52),(.56,.70),(.60,.95),(.62,1.20),(.52,1.42),(.30,1.52)],m,(w/.60,d/.60))
import os
POSE=dict(                                          # локоть и кулак: левая, правая
    stoit=(((-1.02,.04,1.05),(-1.02,-.60,1.00)),((.96,-.46,1.12),(.50,-1.16,1.12))),
    beg=(((-1.00,.14,1.05),(-1.10,-.44,1.00)),((.92,-.56,1.12),(.40,-1.26,1.14))),
    derzhit=(((-.96,-.32,1.08),(-.36,-1.06,1.12)),((.96,-.38,1.12),(.30,-1.20,1.18))),
    udar=(((-1.04,.16,1.05),(-1.12,-.44,1.00)),((.84,-.72,1.15),(.38,-1.46,1.15))),
    blok=(((-1.00,-.34,1.08),(-.46,-1.04,1.12)),((1.00,-.34,1.08),(.46,-1.04,1.12))))
def arms(m,glove,left=None,right=None,r=.17,g=.25):
    r,g=.17,.25; left,right=POSE[os.environ.get('POSE','stoit')]
    for q,(e,h) in((-1,left),(1,right)):
        s=(q*.56,0,1.30); ball(s,r+.06,m); cyl(s,e,r+.03,m,r); ball(e,r,m); e2,h2=V(e),V(h); cyl(e,h,r,m,r*.95); cyl(e2.lerp(h2,.55),e2.lerp(h2,.9),r*1.28,glove,r*1.4); ball(h,g*.92,'gaunt',(1,1.05,.9)); fist(h2,(h2-e2).normalized(),q,g); ell_(s,q)
def fist(h,d,q,g):
    side=d.cross(V((0,0,1))).normalized() if abs(d.z)<.95 else V((1,0,0)); up=side.cross(d).normalized()
    for i in range(3): c=h+d*g*.62+side*(i-1)*g*.62+up*g*.30; cyl(c-d*g*.5+up*g*.12,c,g*.33,'gaunt',g*.33,14); ball(c,g*.35,'gaunt')
def ell_(s,q):                                      # наплечник из трёх лам
    if WHO in('saw','convict'): return
    c=V(s)+V((q*.05,0,.03))
    for i,(rr,dz) in enumerate(((.25,.03),(.285,-.09),(.30,-.21))): o=ball(c+V((q*.03*i,0,dz)),rr,'plate',(1.05,1.1,.60),(0,q*.55,0))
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
def scarf(m):
    tor((0,-.02,1.46),.44,.13,m,(0,0,0),(1.05,.95,1))
def diver():
    legs('canvas','lead'); trunk('canvas',.64,.50); arms('canvas','lead')
    for q in(-1,1):
        cyl((q*.27,.52,.72),(q*.27,.52,1.42),.235,'brass'); ball((q*.27,.52,1.42),.235,'brass'); ball((q*.27,.52,.72),.235,'brass'); tor((q*.27,.52,1.22),.24,.035,'iron'); tor((q*.27,.52,.90),.24,.035,'iron')
    lathe([(.86,1.22),(.80,1.36),(.62,1.46),(.50,1.50)],'copper',(1,.80)); tor((0,0,1.24),.85,.05,'brass',(0,0,0),(1,.80,1))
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
def ringer():
    lathe([(.76,.10),(.70,.45),(.60,.85),(.60,1.20),(.46,1.46)],'cloth',(1,.86)); 
    for q in(-1,1): ball((q*.28,-.42,.12),.21,'boot',(.95,1.35,.6))
    arms('cloth','skin'); scarf('team')
    cape('team',.98,.60)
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
    ball((0,0,2.02),.76,'gold',(1,1,.94)); tor((0,0,2.02),.765,.06,'iron')
    for q,az in((-1,-78),(1,78),(0,180)):
        t=math.radians(az); d=V((math.sin(t),-math.cos(t),0)); pts=[V((0,0,2.60))+d*.10,V((0,0,2.86))+d*.52,V((0,0,2.70))+d*.98,V((0,0,2.30))+d*1.26]; m='plum' if q else 'steel'
        horn([pts[0]-d*.2]+pts,(.44,.46,.40,.27,.12),m)
        ball(pts[-1]+V((0,0,-.12)),.21,'gold'); tor(pts[-1]+V((0,0,-.12)),.205,.035,'dark')
    ball((0,0,2.46),.60,'plum',(1,1,.62)); face(.78,2.16,1.84,-.79)
def h_buoy():                                       # Буй: полосатый конус, сверху фонарь в клетке
    P=[(.80,1.52),(.80,1.72),(.72,1.98),(.58,2.24),(.46,2.46),(.34,2.62)]; tor((0,0,1.50),.86,.17,'coat')
    for (a,b),m in zip(zip(P,P[1:]),('teal','steel','teal','steel','teal')): lathe([a,b],m)
    for i in range(6): t=i*math.tau/6+.3; ball((math.sin(t)*.92,-math.cos(t)*.92,1.58),.10,'steel',(1,1,.8))
    cyl((0,0,2.60),(0,0,2.70),.40,'iron'); ball((0,0,2.92),.24,'eye_') 
    for i in range(4): t=i*math.tau/4+.78; tube([(math.sin(t)*.36,math.cos(t)*.36,2.66),(math.sin(t)*.36,math.cos(t)*.36,3.00),(0,0,3.24)],.05,'iron')
    face(.80,2.08,1.74,-.79)
def clock():
    legs('trouser','boot'); trunk('vest',.60,.46); arms('shirt','glove'); box((0,-.44,1.02),(.10,.08,.72),'brass',bev=.03); tube([(.06,-.50,.92),(.24,-.56,.78),(.42,-.44,.94)],.03,'brass')
    cape('team',.86,.56); scarf('team')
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
    box((0,-.55,1.50),(.30,.08,.25),'iron'); ball((0,-.60,1.50),.06,'dark')
    k8=dict(n=8,rot=(0,0,math.pi/8))
    lathe([(.70,1.56),(.76,1.90),(.76,2.36),(.60,2.70),(.0,2.74)],'steel',**k8); made[-1][0].data.shade_flat(); lathe([(.80,2.32),(.80,2.46)],'iron',**k8)
    box((0,-.70,2.08),(.78,.14,.34),'dark',bev=.0)
    for q in(-1,1): ball((q*.21,-.80,2.08),.11,'eye'); box((q*.13,-.74,1.74),(.06,.10,.16),'dark',bev=0)
    box((0,0,2.75),(1.24,.17,.07),'iron',bev=.02); box((0,0,2.76),(.17,1.24,.07),'iron',bev=.02); cyl((0,0,2.76),(0,0,2.86),.17,'iron',.13)
    for q in(-1,1): ball((q*.48,0,2.80),.055,'dark'); ball((0,q*.48,2.80),.055,'dark'); ball((q*.52,.28,1.60),.05,'dark')
    for i in range(8): t=i*math.tau/8; ball((math.cos(t)*.82,math.sin(t)*.82,2.37),.05,'dark')
    box((0,-.44,.70),(.74,.10,.17),'team',bev=.03); cape('team',.78,.56,1.36)
def saw():
    legs('trouser','boot'); trunk('leather',.66,.50); arms('skin','glove',r=.18,g=.25); cape('team',.95,.62); box((0,-.50,.94),(.66,.08,.72),'leather',bev=.05); box((0,-.50,.72),(1.0,.12,.13),'iron')
    for q in(-1,1):
        c=V((q*.74,.0,1.50)); n=V((q*.62,-.18,.80)).normalized(); R=V((0,0,1)).rotation_difference(n); blade(c,n,.37,9,'steel',1.34,.09); cyl(c+n*.02,c+n*.12,.18,'copper',.14)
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
if not WHO.startswith('b_'): rags(l=.98 if FAM!='ringer' else 1.2,w=.72)
def flap(l=.62,w=.19):
    def f(u,v): x=(u-.5)*2*lerp(w,w*1.25,v); return (x,-.50-.10*v+.03*math.sin(u*9),.98-l*v+(.06*abs(math.sin(u*9)) if v>.94 else 0))
    sheet(f,'team')
globals()[WHO if WHO.startswith('b_') else FAM]()
if FAM!='ringer' and not WHO.startswith('b_'): flap()
if FAM=='ringer':
    def f(u,v): return ((u-.5)*lerp(.40,.52,v),-(lerp(.56,.70,v)+.02*math.sin(u*9)),1.02-.80*v)
    sheet(f,'team')
if WHO=='diver': cape('team',.80,.50,1.30)
if not WHO.startswith('b_'):                          # суше и стройнее: голова меньше, талия уже, ноги длиннее
    bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get(); L=[(o,bpy.data.meshes.new_from_object(o.evaluated_get(dg)),o.matrix_world.copy(),mm) for o,mm in made]
    for o,me,M,mm in L:
        P=[M@v.co for v in me.vertices]; zc=(min(p.z for p in P)+max(p.z for p in P))/2
        for v,p in zip(me.vertices,P):
            if zc>=(1.40 if FAM=='ringer' and mm in('bronze','brass','porc','gold','teal','plum','steel','coat','dark') and not(mm=='coat' and max(p.z for p in P)>1.75-0 and WHO!='buoy') else 1.62): h=Matrix.Rotation(math.radians(-dict(clock=46,ringer=32,convict=42,saw=42,diver=36).get(FAM,30)),3,'X')@V((p.x*.71,p.y*.71,(p.z-1.85)*.72)); q=V((h.x,h.y-.17,h.z+2.02))
            else:
                z=p.z; k=lerp(1.0,.78,min(1,z/.8)) if z<.8 else .78+.30*min(1,(z-.8)/.5); q=V((p.x*k,p.y*k,z if z<.35 else .35+(z-.35)*1.95 if z<.72 else z+.35))
            q.y-=max(0,min(q.z,1.8)-1.0)*.12; v.co=q
        o.modifiers.clear(); o.data=me; o.matrix_world=Matrix.Identity(4)
root=bpy.data.objects.new('root',None); bpy.context.collection.objects.link(root); bpy.context.view_layer.update()
names=sorted({m for _,m in made})
def em(c):
    m=bpy.data.materials.new('e'); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); e=t.nodes.new('ShaderNodeEmission'); y=t.nodes.new('ShaderNodeOutputMaterial'); e.inputs[0].default_value=(*c,1); t.links.new(e.outputs[0],y.inputs[0]); return m
for i,(o,m) in enumerate(made):
    o.data.materials.clear(); o.data.materials.append(em((((i*37)%251+1)/255,(i//251)/255,(names.index(m)*8+4)/255))); o.parent=root
W=4.4; TH=math.radians(float(__import__('os').environ.get('EL','74'))); D=30; ZM=1.55
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=W; co=bpy.data.objects.new('c',cam); co.location=(0,-D*math.cos(TH),ZM+D*math.sin(TH)); co.rotation_euler=(math.pi/2-TH,0,0); bpy.context.collection.objects.link(co); sc.camera=co
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(1,1,1,1); w.node_tree.nodes['Background'].inputs[1].default_value=.11
l=bpy.data.lights.new('s','SUN'); l.energy=3.3; l.angle=.05; l.use_shadow=False; s=bpy.data.objects.new('s',l); s.rotation_euler=V((.70,.46,-.58)).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(s)
l2=bpy.data.lights.new('s2','SUN'); l2.energy=.9; l2.angle=.05; l2.use_shadow=False; s2=bpy.data.objects.new('s2',l2); s2.rotation_euler=V((-.92,-.25,-.30)).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(s2)
r=sc.render; r.engine='CYCLES'; sc.cycles.max_bounces=2; r.film_transparent=True; r.resolution_x=r.resolution_y=704; r.image_settings.color_mode='RGBA'
clay=bpy.data.materials.new('clay'); clay.use_nodes=True; b=clay.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(.8,.8,.8,1); b.inputs['Roughness'].default_value=.5
dm=bpy.data.materials.new('d'); dm.use_nodes=True; t=dm.node_tree; t.nodes.clear(); e=t.nodes.new('ShaderNodeEmission'); y=t.nodes.new('ShaderNodeOutputMaterial'); g=t.nodes.new('ShaderNodeCameraData'); mr=t.nodes.new('ShaderNodeMapRange'); mr.inputs['From Min'].default_value=D+3; mr.inputs['From Max'].default_value=D-3; t.links.new(g.outputs['View Z Depth'],mr.inputs[0]); t.links.new(mr.outputs[0],e.inputs[0]); t.links.new(e.outputs[0],y.inputs[0])
def go(n,ov,spp,dn,view): sc.view_layers[0].material_override=ov; sc.cycles.samples=spp; sc.cycles.use_denoising=dn; r.dither_intensity=0; sc.cycles.pixel_filter_type='BLACKMAN_HARRIS' if dn else 'BOX'; sc.cycles.filter_width=1.5 if dn else .01; sc.view_settings.view_transform=view; r.filepath=OUT+n; bpy.ops.render.render(write_still=True)
BASE=OUT
for k in TURNS:                                       # одна сборка модели, много поворотов
    d=k*11.25; root.rotation_euler=(0,0,math.radians(90-d if not WHO.startswith('b_') else math.degrees(math.atan2(-math.cos(math.radians(d)),-math.sin(math.radians(d)))))); OUT='%s_%d'%(BASE,k)
    go('_c.png',clay,12,True,'Standard'); l.use_shadow=True; go('_s.png',clay,12,True,'Standard'); l.use_shadow=False; go('_d.png',dm,1,False,'Raw'); go('_i.png',None,1,False,'Raw'); json.dump(names,open(OUT+'.json','w'))
