# Сцена меню: площадка бойца и арена на одной цепи через колесо. Рендер с прозрачным фоном.
import bpy, sys, math, random
from mathutils import Vector
OUT, WHAT, SCALE = sys.argv[1], sys.argv[2], int(sys.argv[3])
random.seed(5)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene; TH=math.radians(26); C,Sn=math.cos(TH),math.sin(TH)
def P(px,py,y=0.0): return Vector(((px-960)/100, y, ((540-py)/100-y*Sn)/C))     # точка кадра 1920x1080 на глубине y
def mat(name,base,rough=.45,metal=.9,bump=.35,scale=5.0,emit=None,es=0):
    m=bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; n=t.nodes; b=n['Principled BSDF']
    b.inputs['Metallic'].default_value=metal
    tc=n.new('ShaderNodeTexCoord')
    vo=n.new('ShaderNodeTexVoronoi'); vo.inputs['Scale'].default_value=scale
    no=n.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value=scale*2.2; no.inputs['Detail'].default_value=8
    t.links.new(tc.outputs['Object'],vo.inputs['Vector']); t.links.new(tc.outputs['Object'],no.inputs['Vector'])
    mx=n.new('ShaderNodeMath'); mx.operation='ADD'; t.links.new(vo.outputs['Distance'],mx.inputs[0]); t.links.new(no.outputs['Fac'],mx.inputs[1])
    bp=n.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=bump; bp.inputs['Distance'].default_value=.06
    t.links.new(mx.outputs[0],bp.inputs['Height']); t.links.new(bp.outputs['Normal'],b.inputs['Normal'])
    cr=n.new('ShaderNodeValToRGB'); cr.color_ramp.elements[0].position=.32; cr.color_ramp.elements[1].position=.72
    cr.color_ramp.elements[0].color=(*[c*.45 for c in base],1); cr.color_ramp.elements[1].color=(*base,1)
    t.links.new(no.outputs['Fac'],cr.inputs['Fac']); t.links.new(cr.outputs['Color'],b.inputs['Base Color'])
    rr=n.new('ShaderNodeMapRange'); rr.inputs['To Min'].default_value=rough-.12; rr.inputs['To Max'].default_value=rough+.2
    t.links.new(no.outputs['Fac'],rr.inputs['Value']); t.links.new(rr.outputs['Result'],b.inputs['Roughness'])
    if emit: b.inputs['Emission Color'].default_value=(*emit,1); b.inputs['Emission Strength'].default_value=es
    return m
IRON=mat('iron',(.16,.155,.17),.42,.9,.5,4); DARK=mat('dark',(.07,.066,.07),.5,.85,.5,3); EDGE=mat('edge',(.30,.27,.25),.35,1,.35,6)
BRASS=mat('brass',(.55,.32,.12),.38,1,.4,6); LINK=mat('link',(.20,.185,.18),.4,1,.4,9); WOOD=mat('wood',(.17,.085,.04),.75,0,.5,3)
def add(o,m,bev=0,smooth=True):
    o.data.materials.clear(); o.data.materials.append(m)
    if bev:
        b=o.modifiers.new('b','BEVEL'); b.width=bev; b.segments=3; b.limit_method='ANGLE'
    if smooth: bpy.ops.object.shade_auto_smooth() if hasattr(bpy.ops.object,'shade_auto_smooth') else bpy.ops.object.shade_smooth()
    return o
def cyl(at,r,h,m,rot=(0,0,0),v=96,bev=.03):
    bpy.ops.mesh.primitive_cylinder_add(radius=r,depth=h,location=at,rotation=rot,vertices=v); return add(bpy.context.object,m,bev)
def box(at,s,m,rot=(0,0,0),bev=.04):
    bpy.ops.mesh.primitive_cube_add(size=1,location=at,rotation=rot); o=bpy.context.object; o.scale=s; bpy.ops.object.transform_apply(location=False,rotation=False); return add(o,m,bev)
def ball(at,r,m,s=(1,1,1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r,location=at,segments=64,ring_count=40); o=bpy.context.object; o.scale=s; return add(o,m)
def tor(at,R,r,m,rot=(0,0,0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R,minor_radius=r,location=at,rotation=rot,major_segments=72,minor_segments=16); return add(bpy.context.object,m)
base=None
def link(at,dirv,roll,size,m=LINK):
    global base
    if base is None:
        bpy.ops.mesh.primitive_torus_add(major_radius=.5,minor_radius=.17,major_segments=32,minor_segments=12)
        base=bpy.context.object; base.data.materials.append(LINK)
        for v in base.data.vertices: v.co.x*=1.5 if True else 1
        bpy.ops.object.shade_smooth(); base.hide_render=True
    o=base.copy(); o.hide_render=False; bpy.context.collection.objects.link(o)
    q=dirv.to_track_quat('X','Z'); o.rotation_mode='QUATERNION'
    from mathutils import Quaternion
    o.rotation_quaternion=q@Quaternion((1,0,0),roll); o.location=at; o.scale=(size,)*3
def chain(pts,size):
    step=size*1.12; d=0; k=0; seg=[]
    for a,b in zip(pts,pts[1:]):
        L=(b-a).length
        while d<=L: seg.append((a.lerp(b,d/L),(b-a).normalized())); d+=step
        d-=L
    for k,(p,v) in enumerate(seg): link(p,v,math.radians(45 if k%2 else -45),size)
def sag(a,b,drop,n=24): return [a.lerp(b,i/n)+Vector((0,0,-drop*4*(i/n)*(1-i/n))) for i in range(n+1)]
def rivets(c,R,n,m,r=.06):
    for i in range(n):
        a=math.tau*i/n; ball(c+Vector((math.cos(a)*R,math.sin(a)*R,0)),r,m,(1,1,.6))

W=P(680,78)
if WHAT in('all','hero'):
    c=P(330,890)                                   # площадка бойца: чугунный диск
    cyl(c-Vector((0,0,.22)),2.6,.44,IRON,bev=.07); cyl(c-Vector((0,0,.6)),2.2,.5,DARK,bev=.1)
    tor(c+Vector((0,0,.02)),2.4,.08,EDGE); tor(c+Vector((0,0,.02)),1.65,.035,EDGE); rivets(c+Vector((0,0,.03)),2.04,20,EDGE)
    for a in range(0,360,45):
        v=Vector((math.cos(math.radians(a)),math.sin(math.radians(a)),0)); box(c+v*2.55-Vector((0,0,.22)),(.3,.34,.62),EDGE,(0,0,math.radians(a)),.05)
    for sx in(-1,1):                               # по бокам уходят вверх две цепи
        e=c+Vector((sx*2.7,0,.05)); tor(e+Vector((0,0,.16)),.24,.075,EDGE,(math.pi/2,0,0))
        chain([e+Vector((0,0,.42)),Vector((e.x,0,9)) if sx<0 else Vector((e.x,0,W.z))],.36)
    chain([c-Vector((0,0,.9)),c-Vector((0,0,5))],.36)
if WHAT in('all','core'):
    c=P(330,890); b=c+Vector((1.42,-1.35,.62))
    ball(b,.64,DARK); tor(b,.64,.06,EDGE,(math.radians(70),math.radians(18),0)); cyl(b+Vector((-.28,-.1,.58)),.17,.18,EDGE,(0,math.radians(-26),0),32); 
    chain(sag(b+Vector((-.33,-.12,.70)),c+Vector((-.35,-1.55,.14)),.2)+sag(c+Vector((-.35,-1.55,.14)),c+Vector((-1.70,-.60,1.30)),.35)[1:],.25)
if WHAT in('all','arena'):
    c=P(1140,455); H=math.pi/4; Rr=3.78; s=Rr*math.sqrt(2)
    box(c-Vector((0,0,.34)),(s,s,.68),IRON,(0,0,H),.07); box(c-Vector((0,0,.86)),(s*.8,s*.8,.5),DARK,(0,0,H),.1)
    bpy.ops.mesh.primitive_plane_add(size=s*.955,location=c+Vector((0,0,.012)),rotation=(0,0,H)); top=bpy.context.object
    m=bpy.data.materials.new('top'); m.use_nodes=True; n=m.node_tree.nodes; t=n.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(sys.argv[4])
    b=n['Principled BSDF']; b.inputs['Roughness'].default_value=.6; m.node_tree.links.new(t.outputs['Color'],b.inputs['Base Color'])
    m.node_tree.links.new(t.outputs['Color'],b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value=.55; top.data.materials.append(m)
    u=s*.955
    def cell(i,j): return c+Vector((math.cos(H)*i-math.sin(H)*j,math.sin(H)*i+math.cos(H)*j,0))*u
    for i,j,k in [(-.27,.25,0),(.0,.29,1),(.27,.24,0),(-.29,-.02,1),(.29,.0,0),(-.26,-.27,1),(.02,-.29,0),(.27,-.25,1),(-.14,.27,1),(.14,-.27,1)]:
        z=.56 if k==0 else .5
        box(cell(i,j)+Vector((0,0,z/2+.01)),(.62,.62,z),EDGE if k==0 else WOOD,(0,0,H),.045)
        if k:
            for q in(-1,1): box(cell(i,j)+Vector((0,0,z/2+.01))+Vector((-math.sin(H)*q*.2,math.cos(H)*q*.2,0)),(.65,.08,z+.03),BRASS,(0,0,H),.01)
    for sx in(-1,1):
        e=c+Vector((sx*3.8,0,0)); box(e-Vector((0,0,.3)),(.44,.5,.84),EDGE,(0,0,0),.06); tor(e+Vector((0,0,.24)),.24,.075,EDGE,(math.pi/2,0,0))
        chain([e+Vector((0,0,.5)),Vector((e.x,0,9)) if sx>0 else Vector((e.x,0,W.z))],.36)
    for k in range(9):
        for sx in(-1,1):
            f=(k+.5)/9; p=c+Vector((sx*Rr*(1-f),-Rr*f,-.34)); ball(p+Vector((sx*.02,-.02,0)),.065,EDGE)
if WHAT in('all','wheel'):
    c=W; a=(math.pi/2,0,0)                        # колесо: через него перекинута цепь
    tor(c-Vector((0,.16,0)),.74,.075,EDGE,a); tor(c+Vector((0,.16,0)),.74,.075,EDGE,a); cyl(c,.66,.2,IRON,a); cyl(c,.24,.6,EDGE,a,48); cyl(c-Vector((0,.34,0)),.12,.1,BRASS,a,32)
    for k in range(5):
        g=math.tau*k/5+.3; ball(c+Vector((math.cos(g)*.46,-.1,math.sin(g)*.46)),.07,EDGE)
    chain([c+Vector((math.cos(math.pi*k/24)*.8,0,math.sin(math.pi*k/24)*.8)) for k in range(25)],.36)
    for y in(.42,): box(c+Vector((0,y,.9)),(.34,.1,2.3),IRON)
if WHAT in('all','body'):                          # временное тело под нарисованным портретом
    c=P(330,890)
    def tube(a,b,r0,r1,m,bev=.03):
        d=b-a; bpy.ops.mesh.primitive_cone_add(radius1=r0,radius2=r1,depth=d.length,location=(a+b)/2,vertices=64); o=bpy.context.object; o.rotation_mode='QUATERNION'; o.rotation_quaternion=d.to_track_quat('Z','Y'); return add(o,m,bev)
    V=lambda x,y,z: c+Vector((x,y,z))
    for q in(-1,1):
        ball(V(q*.66,-.32,.2),.42,IRON,(.95,1.45,.62)); tube(V(q*.64,0,.12),V(q*.60,0,1.02),.40,.36,IRON); tor(V(q*.64,0,.3),.42,.05,EDGE); tor(V(q*.62,0,.62),.40,.04,EDGE)
        ball(V(q*.60,-.14,1.08),.37,EDGE,(1,.9,.95)); tube(V(q*.58,0,1.1),V(q*.48,0,1.9),.40,.52,DARK)
        tube(V(q*1.62,0,3.1),V(q*1.72,-.12,2.1),.40,.34,DARK); tube(V(q*1.72,-.12,2.35),V(q*1.70,-.22,1.62),.46,.34,IRON); tor(V(q*1.71,-.16,2.2),.45,.05,EDGE,(.12,0,0))
        o=box(V(q*1.70,-.26,1.36),(.60,.62,.56),DARK,(0,0,0),.17)
        for f in range(4): box(V(q*1.70+(f-1.5)*.145,-.57,1.40),(.125,.16,.30),EDGE,(0,0,0),.05)
    for k in range(4): tube(V(0,0,1.52+k*.27),V(0,0,1.86+k*.27),1.12-k*.055,.92-k*.03,IRON if k%2 else DARK,.03)
    tube(V(0,0,2.5),V(0,0,2.74),.98,.98,DARK); box(V(0,-.98,2.62),(.46,.16,.36),BRASS,(0,0,0),.05); tube(V(0,0,2.7),V(0,0,3.9),.98,1.4,DARK)
def area(at,to,size,e,col):
    l=bpy.data.lights.new('l','AREA'); l.size=size; l.energy=e; l.color=col; o=bpy.data.objects.new('l',l); o.location=at; o.rotation_euler=(Vector(to)-Vector(at)).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(o)
area((-9,-9,11),(-3,0,0),5,2900,(.78,.86,1)); area((9,-3,3),(0,0,-1),4,2300,(1,.42,.13)); area((2,-6,-9),(0,0,-2),8,620,(1,.30,.08)); area((1,-6,12),(1.3,0,1),4,1500,(1,.85,.7))
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.05,.055,.07,1); w.node_tree.nodes['Background'].inputs[1].default_value=.8
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=19.2; o=bpy.data.objects.new('c',cam); D=30
o.location=(0,-D*C,D*Sn); o.rotation_euler=(math.pi/2-TH,0,0); bpy.context.collection.objects.link(o); sc.camera=o
sc.render.engine='CYCLES'; sc.cycles.samples=48; sc.cycles.use_denoising=True; sc.render.film_transparent=True; sc.render.resolution_x=1920; sc.render.resolution_y=1080; sc.render.resolution_percentage=SCALE
sc.view_settings.view_transform='AgX'; sc.view_settings.look='AgX - Medium High Contrast'; sc.render.image_settings.color_mode='RGBA'; sc.render.filepath=OUT
bpy.ops.render.render(write_still=True)
