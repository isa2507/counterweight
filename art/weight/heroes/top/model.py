# model.py имя поворот выход : персонаж с крупной головой -> _c свет, _d глубина, _i деталь и материал
import bpy, sys, math, json, random
from mathutils import Vector as V, Matrix
WHO,YAW,OUT=sys.argv[1],float(sys.argv[2]),sys.argv[3]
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
def sheet(f,m,nu=40,nv=30,th=.05):
    vs=[f(i/(nu-1),j/(nv-1)) for j in range(nv) for i in range(nu)]; fs=[(j*nu+i,j*nu+i+1,(j+1)*nu+i+1,(j+1)*nu+i) for j in range(nv-1) for i in range(nu-1)]
    me=bpy.data.meshes.new('s'); me.from_pydata(vs,[],fs); o=bpy.data.objects.new('s',me); bpy.context.collection.objects.link(o); [x.select_set(False) for x in bpy.data.objects]; o.select_set(True); bpy.context.view_layer.objects.active=o; add(m); s=o.modifiers.new('w','SOLIDIFY'); s.thickness=th; return o
def on(r,az,el,c=(0,0,2.05)): a,e=math.radians(az),math.radians(el); return V(c)+V((math.sin(a)*math.cos(e),-math.cos(a)*math.cos(e),math.sin(e)))*r
# ---- общее коренастое тело: плечи широкие, ноги короткие
def legs(m,boot,step=-.20,r=.19):
    for q in(-1,1):
        y=q*step; cyl((q*.27,0,.76),(q*.44,y,.28),r,m,r*.92); ball((q*.46,y-.10,.17),.235,boot,(.92,1.32,.66)); cyl((q*.46,y-.02,.20),(q*.42,y,.44),.20,boot,.215)
def trunk(m,w=.60,d=.46): lathe([(.0,.52),(.46,.52),(.56,.70),(.60,.95),(.62,1.20),(.52,1.42),(.30,1.52)],m,(w/.60,d/.60))
def arms(m,glove,left=((-1.06,-.30,1.05),(-.74,-1.02,1.0)),right=((1.12,-.34,1.05),(1.0,-1.22,.95)),r=.18,g=.25):
    for q,(e,h) in((-1,left),(1,right)):
        s=(q*.56,0,1.30); ball(s,.27,m); cyl(s,e,r+.03,m,r); ball(e,r,m); e2,h2=V(e),V(h); cyl(e,h,r,m,r*.95); cyl(e2.lerp(h2,.55),e2.lerp(h2,.9),r*1.28,glove,r*1.4); ball(h,g*.92,'gaunt',(1,1.05,.9)); fist(h2,(h2-e2).normalized(),q,g); ell_(s,q)
def fist(h,d,q,g):
    side=d.cross(V((0,0,1))).normalized() if abs(d.z)<.95 else V((1,0,0)); up=side.cross(d).normalized()
    for i in range(4):
        c=h+d*g*.62+side*(i-1.5)*g*.50+up*g*.18; cyl(c,c-up*g*.75+d*g*.10,g*.27,'gaunt',g*.24,12); ball(c,g*.29,'gaunt')
    cyl(h-side*q*g*.9,h-side*q*g*.55+d*g*.75-up*g*.3,g*.27,'gaunt',g*.22,12)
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
    def f(u,v): x=(u-.5)*2*lerp(w*.8,w*1.28,v); return (x,.40+.30*v+.05*math.sin(u*14)*v-.16*(2*u-1)**2,z-l*v+(.07*abs(math.sin(u*13)))*(1 if v>.95 else 0))
    sheet(f,m)
lerp=lambda a,b,t:a+(b-a)*t
def scarf(m):
    tor((0,-.02,1.46),.44,.13,m,(0,0,0),(1.05,.95,1))
def diver():
    legs('canvas','lead'); trunk('canvas',.64,.50); arms('canvas','lead')
    for q in(-1,1):
        cyl((q*.27,.52,.72),(q*.27,.52,1.42),.235,'brass'); ball((q*.27,.52,1.42),.235,'brass'); ball((q*.27,.52,.72),.235,'brass'); tor((q*.27,.52,1.22),.24,.035,'iron'); tor((q*.27,.52,.90),.24,.035,'iron')
    lathe([(.86,1.22),(.80,1.36),(.62,1.46),(.50,1.50)],'copper',(1,.80)); tor((0,0,1.24),.85,.05,'brass',(0,0,0),(1,.80,1))
    for a in range(-80,81,32): t=math.radians(a); ball((math.sin(t)*.74,-math.cos(t)*.60,1.39),.055,'brass')
    c=(0,-.02,2.10); ball(c,.80,'copper',(1,1,.98)); tor((0,-.02,1.50),.56,.085,'brass')
    for az,el,R in((0,-4,.36),(-82,2,.23),(82,2,.23),(0,62,.20)):
        n=on(1,az,el,(0,0,0)); p=V(c)+n*.70; cyl(p,p+n*.15,R+.075,'brass',R+.05); cyl(p+n*.10,p+n*.165,R*.96,'glass',R*.92)
        for i in range(8 if R>.3 else 6):
            q=V((0,0,1)).rotation_difference(n); t=i*math.tau/(8 if R>.3 else 6); ball(p+n*.13+q@V((math.cos(t)*(R+.035),math.sin(t)*(R+.035),0)),.032,'iron')
        if R>.3:
            q=V((0,0,1)).rotation_difference(n)
            for k in(0,): cyl(p+n*.20+q@V((k,-R,0)),p+n*.20+q@V((k,R,0)),.05,'brass'); cyl(p+n*.20+q@V((-R,k,0)),p+n*.20+q@V((R,k,0)),.05,'brass')
    for q in(-1,1): tube([(q*.27,.62,1.62),(q*.38,.92,1.95),(q*.42,.86,2.35),(q*.34,.58,2.42)],.075,'rubber')
    box((0,-.48,.80),(.62,.09,.16),'team',bev=.03); box((0,-.54,.80),(.22,.07,.22),'brass'); 
def ringer():
    lathe([(.76,.10),(.70,.45),(.60,.85),(.60,1.20),(.46,1.46)],'cloth',(1,.86)); 
    for q in(-1,1): ball((q*.28,-.42,.12),.21,'boot',(.95,1.35,.6))
    arms('cloth','skin'); scarf('team')
    cape('team',.98,.60)
    lathe([(.97,1.42),(.985,1.50),(.88,1.62),(.76,1.84),(.70,2.12),(.66,2.38),(.55,2.58),(.32,2.72),(.0,2.76)],'bronze')
    tor((0,0,1.46),.965,.055,'brass'); tor((0,0,1.70),.835,.03,'brass'); tor((0,0,2.34),.68,.035,'brass'); tor((0,0,2.43),.655,.022,'brass')
    tor((0,0,2.86),.15,.062,'iron',(math.pi/2,0,0)); 
    def slit(u,v): a=lerp(-.60,.60,u); r=.765; return (math.sin(a)*r,-math.cos(a)*r,lerp(2.10,1.84,v)+.04*math.cos(a*3))
    sheet(slit,'dark',30,6,.05)
    for q in(-1,1): ball((q*.22,-.775,1.97),.075,'eye',(1.2,.5,.75))
    for i in range(7): t=math.radians(-150+i*50); 
def clock():
    legs('trouser','boot'); trunk('vest',.60,.46); arms('shirt','glove'); box((0,-.44,1.02),(.10,.08,.72),'brass',bev=.03); tube([(.06,-.50,.92),(.24,-.56,.78),(.42,-.44,.94)],.03,'brass')
    cape('team',.86,.56); scarf('team')
    c=V((0,-.02,2.16)); cyl(c+V((0,.36,0)),c+V((0,-.34,0)),.80,'brass',.80,64,.05); tor(c+V((0,-.34,0)),.76,.075,'copper',(math.pi/2,0,0)); cyl(c+V((0,-.30,0)),c+V((0,-.37,0)),.70,'dial',.70,64)
    for i in range(12):
        t=i*math.tau/12; p=c+V((math.sin(t)*.84,.02,math.cos(t)*.84)); box(p,(.21,.44,.19),'iron',(0,t,0),.03); p=c+V((math.sin(t)*.57,-.385,math.cos(t)*.57)); box(p,(.055 if i%3 else .085,.04,.13 if i%3 else .19),'dark',(0,t,0),.0)
    for a,l,w in((-52,.36,.10),(38,.50,.07)): t=math.radians(a); box(c+V((math.sin(t)*l*.42,-.42,math.cos(t)*l*.42)),(w,.04,l),'dark',(0,t,0),.0)
    ball(c+V((0,-.43,0)),.085,'copper'); ball(c+V((0,.36,0)),.52,'copper',(1,.45,1)); box(c+V((0,.62,0)),(.10,.10,.46),'iron'); box(c+V((0,.72,.0)),(.44,.09,.18),'iron')
    for q in(-1,1): ball(c+V((q*.36,.0,.86)),.25,'copper',(1,1,.8)); ball(c+V((q*.36,0,1.06)),.06,'iron')
def convict():
    legs('stripe','boot'); lathe([(.0,.52),(.46,.52),(.58,.70),(.62,.95),(.62,1.20),(.5,1.42)],'stripe',(1,.8)); arms('skin','skin',r=.18,g=.25)
    box((0,-.02,1.50),(2.02,1.02,.19),'wood',bev=.05)
    for q in(-1,1): box((q*.86,-.02,1.50),(.13,1.07,.24),'iron'); 
    box((0,-.55,1.50),(.30,.08,.25),'iron'); ball((0,-.60,1.50),.06,'dark')
    k8=dict(n=8,rot=(0,0,math.pi/8))
    lathe([(.70,1.56),(.76,1.90),(.76,2.36),(.60,2.70),(.0,2.74)],'iron',**k8); made[-1][0].data.shade_flat(); lathe([(.79,1.56),(.79,1.72)],'brass',**k8); lathe([(.80,2.30),(.80,2.44)],'brass',**k8)
    box((0,-.72,2.12),(.62,.12,.24),'dark',bev=.0)
    for k in(-.16,.16): box((k,-.78,2.12),(.07,.08,.26),'iron',bev=.0)
    for q in(-1,1): ball((q*.27,-.78,2.13),.055,'eye'); ball((q*.17,-.76,1.84),.05,'dark'); ball((q*.0,-.76,1.84),.05,'dark')
    for i in range(8): t=i*math.tau/8; ball((math.cos(t)*.82,math.sin(t)*.82,2.37),.05,'dark')
    box((0,-.44,.70),(.74,.10,.17),'team',bev=.03); cape('team',.78,.56,1.36)
def saw():
    legs('trouser','boot'); trunk('leather',.66,.50); arms('skin','glove',r=.18,g=.25); cape('team',.95,.62); box((0,-.50,.94),(.66,.08,.72),'leather',bev=.05); box((0,-.50,.72),(1.0,.12,.13),'iron')
    for q in(-1,1):
        c=V((q*.86,.0,1.50)); n=V((q*.50,-.18,.85)).normalized(); R=V((0,0,1)).rotation_difference(n); cyl(c-n*.04,c+n*.05,.44,'steel',.44,48,.01); cyl(c+n*.04,c+n*.13,.20,'brass',.15)
        for i in range(14): t=i*math.tau/14; p=R@V((math.cos(t)*.44,math.sin(t)*.44,0)); d=R@V((math.cos(t+.75),math.sin(t+.75),0)); cyl(c+p,c+p+d*.19,.10,'steel',.0,4)
    ball((0,.0,2.12),.68,'hood',(1,1,1.02)); lathe([(.60,1.42),(.70,1.62),(.72,1.90)],'hood')
    def mask(u,v): a=lerp(-1.0,1.0,u); r=.76-.10*v; return (math.sin(a)*r,-math.cos(a)*(r+.05),lerp(2.44,1.54,v)+.10*abs(a)*v)
    sheet(mask,'mask',24,10,.08)
    def eye(u,v): a=lerp(-.62,.62,u); r=.835; return (math.sin(a)*(r-.03),-math.cos(a)*(r+.02),lerp(2.24,2.02,v)-.05*abs(a))
    sheet(eye,'dark',24,4,.04)
    for q in(-1,1): ball((q*.25,-.855,2.12),.06,'eye')
    c=V((0,.10,2.52)); cyl(c-V((.08,0,0)),c+V((.08,0,0)),.56,'steel',.56,48)
    for i in range(12): t=i*math.tau/12; p=c+V((0,math.cos(t)*.52,math.sin(t)*.52)); cyl(p,p+V((0,math.cos(t+.5),math.sin(t+.5)))*.34,.13,'steel',.0,20)
    for q in(-1,1): cyl(c+V((q*.05,0,0)),c+V((q*.12,0,0)),.17,'brass',.13)
# ---- ядра
def b_mine():
    ball((0,0,.9),.72,'iron'); tor((0,0,.9),.72,.05,'copper')
    for az,el in[(a,0) for a in range(0,360,45)]+[(a+22,48) for a in range(0,360,60)]+[(0,90)]: p=on(.70,az,el,(0,0,.9)); n=(p-V((0,0,.9))).normalized(); cyl(p,p+n*.22,.10,'brass',.07); ball(p+n*.22,.075,'copper')
def b_bell(): ball((0,0,.8),.74,'bronze'); tor((0,0,.8),.74,.07,'brass'); tor((0,0,1.02),.68,.03,'brass'); cyl((0,0,1.4),(0,0,1.75),.20,'bronze',.14); tor((0,0,1.86),.15,.05,'iron',(math.pi/2,0,0))
def b_clock():
    ball((0,0,.85),.72,'brass'); n=V((0,-.62,.78)); c=V((0,0,.85)); cyl(c+n*.58,c+n*.76,.50,'copper',.47); cyl(c+n*.70,c+n*.785,.40,'dial',.40); R=V((0,0,1)).rotation_difference(n)
    for i in range(8): t=i*math.tau/8; ball(c+n*.79+R@V((math.cos(t)*.31,math.sin(t)*.31,0)),.035,'dark')
    ball(c+n*.79,.06,'dark'); cyl(c+n*.80,c+n*.80+R@V((.2,.18,0)),.03,'dark')
def b_convict(): ball((0,0,.85),.74,'iron'); box((0,0,.85),(1.54,.34,.34),'dark',bev=.03); box((0,0,.85),(.34,1.54,.34),'dark',bev=.03); tor((0,0,1.68),.15,.06,'iron',(math.pi/2,0,0))
def b_saw():
    ball((0,0,.85),.60,'steel')
    for i in range(14): t=i*math.tau/14; p=V((math.cos(t)*.58,math.sin(t)*.58,.85)); d=V((math.cos(t+.6),math.sin(t+.6),0)); cyl(p,p+d*.32,.15,'steel',.0,4)
    tor((0,0,.85),.62,.07,'brass'); ball((0,0,1.36),.18,'brass',(1,1,.6))
if not WHO.startswith('b_'): rags(l=.98 if WHO!='ringer' else 1.2,w=.72)
def flap(l=.62,w=.19):
    def f(u,v): x=(u-.5)*2*lerp(w,w*1.25,v); return (x,-.50-.10*v+.03*math.sin(u*9),.98-l*v+(.06*abs(math.sin(u*9)) if v>.94 else 0))
    sheet(f,'team')
globals()[WHO]()
if WHO!='ringer' and not WHO.startswith('b_'): flap()
if WHO=='ringer':
    def f(u,v): return ((u-.5)*lerp(.40,.52,v),-(lerp(.56,.70,v)+.02*math.sin(u*9)),1.02-.80*v)
    sheet(f,'team')
if WHO=='diver': cape('team',.80,.50,1.30)
if not WHO.startswith('b_'):                          # суше и стройнее: голова меньше, талия уже, ноги длиннее
    bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get(); L=[(o,bpy.data.meshes.new_from_object(o.evaluated_get(dg)),o.matrix_world.copy(),mm) for o,mm in made]
    for o,me,M,mm in L:
        P=[M@v.co for v in me.vertices]; zc=(min(p.z for p in P)+max(p.z for p in P))/2
        for v,p in zip(me.vertices,P):
            if zc>=(1.40 if WHO=='ringer' and mm in('bronze','brass') else 1.62): h=Matrix.Rotation(math.radians(-20),3,'X')@V((p.x*.71,p.y*.71,(p.z-1.85)*.72)); q=V((h.x,h.y-.17,h.z+2.02))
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
root.rotation_euler=(0,0,math.radians(YAW))
W=4.4; TH=math.radians(float(__import__('os').environ.get('EL','74'))); D=30; ZM=1.55
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=W; co=bpy.data.objects.new('c',cam); co.location=(0,-D*math.cos(TH),ZM+D*math.sin(TH)); co.rotation_euler=(math.pi/2-TH,0,0); bpy.context.collection.objects.link(co); sc.camera=co
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(1,1,1,1); w.node_tree.nodes['Background'].inputs[1].default_value=.11
l=bpy.data.lights.new('s','SUN'); l.energy=3.3; l.angle=.05; s=bpy.data.objects.new('s',l); s.rotation_euler=V((.70,.46,-.58)).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(s)
l2=bpy.data.lights.new('s2','SUN'); l2.energy=.9; l2.angle=.05; s2=bpy.data.objects.new('s2',l2); s2.rotation_euler=V((-.92,-.25,-.30)).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(s2)
r=sc.render; r.engine='CYCLES'; sc.cycles.max_bounces=2; r.film_transparent=True; r.resolution_x=r.resolution_y=1100; r.image_settings.color_mode='RGBA'
clay=bpy.data.materials.new('clay'); clay.use_nodes=True; b=clay.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(.8,.8,.8,1); b.inputs['Roughness'].default_value=.5
dm=bpy.data.materials.new('d'); dm.use_nodes=True; t=dm.node_tree; t.nodes.clear(); e=t.nodes.new('ShaderNodeEmission'); y=t.nodes.new('ShaderNodeOutputMaterial'); g=t.nodes.new('ShaderNodeCameraData'); mr=t.nodes.new('ShaderNodeMapRange'); mr.inputs['From Min'].default_value=D+3; mr.inputs['From Max'].default_value=D-3; t.links.new(g.outputs['View Z Depth'],mr.inputs[0]); t.links.new(mr.outputs[0],e.inputs[0]); t.links.new(e.outputs[0],y.inputs[0])
def go(n,ov,spp,dn,view): sc.view_layers[0].material_override=ov; sc.cycles.samples=spp; sc.cycles.use_denoising=dn; r.dither_intensity=0; sc.cycles.pixel_filter_type='BLACKMAN_HARRIS' if dn else 'BOX'; sc.cycles.filter_width=1.5 if dn else .01; sc.view_settings.view_transform=view; r.filepath=OUT+n; bpy.ops.render.render(write_still=True)
go('_c.png',clay,12,True,'Standard'); go('_d.png',dm,1,False,'Raw'); go('_i.png',None,1,False,'Raw'); json.dump(names,open(OUT+'.json','w'))
