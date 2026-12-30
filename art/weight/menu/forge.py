# Кузница картинок меню: крашеная сталь, пластины, цепи, свет и съёмка. Общая часть для бойца и сцены.
# Каждая вещь снимается дважды: сама и «по предметам» (id), чтобы paint.py провёл контуры.
import bpy, sys, os, math, random
from mathutils import Vector, Matrix, Quaternion
HERE=os.path.dirname(os.path.abspath(__file__))+'/'
random.seed(3); bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
V=lambda x,y,z:Vector((x,y,z))
def steel(name,tint,lo=.62,wear=1.0,metal=.35,rough=.46,tex=1.0,scale=1/4.4):
    m=bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; n=t.nodes; b=n['Principled BSDF']; L=t.links.new
    tc=n.new('ShaderNodeTexCoord'); mp=n.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(scale,)*3; L(tc.outputs['Object'],mp.inputs[0])
    ti=n.new('ShaderNodeTexImage'); ti.image=bpy.data.images.load(HERE+'src/steel.webp',check_existing=True); ti.projection='BOX'; ti.projection_blend=.25; L(mp.outputs[0],ti.inputs[0])
    gm=n.new('ShaderNodeGamma'); gm.inputs[1].default_value=1.55*tex; L(ti.outputs[0],gm.inputs[0])
    mu=n.new('ShaderNodeMix'); mu.data_type='RGBA'; mu.blend_type='MULTIPLY'; mu.inputs[0].default_value=1; L(gm.outputs[0],mu.inputs[6]); mu.inputs[7].default_value=(*[c*2.6 for c in tint],1)
    ao=n.new('ShaderNodeAmbientOcclusion'); ao.inputs['Distance'].default_value=.22; ao.samples=8
    rp=n.new('ShaderNodeMapRange'); rp.inputs['From Min'].default_value=.25; rp.inputs['From Max'].default_value=.95; rp.inputs['To Min'].default_value=lo*.18; L(ao.outputs['AO'],rp.inputs[0])
    dk=n.new('ShaderNodeMix'); dk.data_type='RGBA'; dk.blend_type='MULTIPLY'; dk.inputs[0].default_value=1; L(mu.outputs[2],dk.inputs[6]); L(rp.outputs[0],dk.inputs[7])
    # стёртые светлые кромки: там, где скруглённая нормаль расходится с настоящей
    bv=n.new('ShaderNodeBevel'); bv.samples=6; bv.inputs[0].default_value=.026; ge=n.new('ShaderNodeNewGeometry')
    dt=n.new('ShaderNodeVectorMath'); dt.operation='DOT_PRODUCT'; L(bv.outputs[0],dt.inputs[0]); L(ge.outputs['Normal'],dt.inputs[1])
    ns=n.new('ShaderNodeTexNoise'); ns.inputs['Scale'].default_value=7; ns.inputs['Detail'].default_value=6; L(tc.outputs['Object'],ns.inputs['Vector'])
    ed=n.new('ShaderNodeMapRange'); ed.inputs['From Min'].default_value=.985; ed.inputs['From Max'].default_value=.80; L(dt.outputs['Value'],ed.inputs[0])
    nm=n.new('ShaderNodeMapRange'); nm.inputs['From Min'].default_value=.34; nm.inputs['From Max'].default_value=.60; L(ns.outputs[0],nm.inputs[0])
    em=n.new('ShaderNodeMath'); em.operation='MULTIPLY'; L(ed.outputs[0],em.inputs[0]); L(nm.outputs[0],em.inputs[1])
    e2=n.new('ShaderNodeMath'); e2.operation='MULTIPLY'; e2.inputs[1].default_value=wear; L(em.outputs[0],e2.inputs[0])
    wr=n.new('ShaderNodeMix'); wr.data_type='RGBA'; L(e2.outputs[0],wr.inputs[0]); L(dk.outputs[2],wr.inputs[6]); wr.inputs[7].default_value=(.86,.70,.55,1)
    L(wr.outputs[2],b.inputs['Base Color']); b.inputs['Metallic'].default_value=metal; b.inputs['Roughness'].default_value=rough; b.inputs['Specular IOR Level'].default_value=.45
    bw=n.new('ShaderNodeRGBToBW'); L(ti.outputs[0],bw.inputs[0]); bp=n.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=.45; bp.inputs['Distance'].default_value=.05; L(bw.outputs[0],bp.inputs['Height']); L(bp.outputs[0],b.inputs['Normal'])
    return m
IRON=steel('iron',(.250,.226,.226)); DARK=steel('dark',(.135,.120,.122),wear=.8); LINK=steel('link',(.34,.30,.28),wear=1.1,metal=.45,rough=.38)
BRASS=steel('brass',(.52,.34,.15),wear=.9,metal=.45); SKIN=steel('skin',(.040,.034,.035),wear=.15,metal=0,rough=.8,tex=.7); RED=steel('red',(.235,.012,.005),lo=.4,wear=.0,metal=0,rough=.9,tex=.55); BONE=steel('bone',(.60,.50,.38),wear=.1,metal=0,rough=.8,tex=.5)
FREE={'link','brass','red','bone'}                # это броня не перекрашивает
made=[]
def done(o,m,bev=0,name=None):
    o.data.materials.clear(); o.data.materials.append(m); made.append((o,m))
    if bev: b=o.modifiers.new('b','BEVEL'); b.width=bev; b.segments=3; b.limit_method='ANGLE'; b.angle_limit=.6
    for p in o.data.polygons: p.use_smooth=True
    return o
def sheet(fn,nu,nv,m,thick=.045,loop=False,at=None,rot=None):       # пластина по точкам fn(u,v), с толщиной
    vs=[fn(i/(nu if loop else nu-1),j/(nv-1)) for j in range(nv) for i in range(nu)]
    fs=[(j*nu+i,j*nu+(i+1)%nu,(j+1)*nu+(i+1)%nu,(j+1)*nu+i) for j in range(nv-1) for i in range(nu if loop else nu-1)]
    me=bpy.data.meshes.new('s'); me.from_pydata([tuple(v) for v in vs],[],fs); me.validate(); o=bpy.data.objects.new('s',me); bpy.context.collection.objects.link(o)
    if thick: s=o.modifiers.new('s','SOLIDIFY'); s.thickness=thick; s.offset=0
    done(o,m); e=o.modifiers.new('e','EDGE_SPLIT'); e.split_angle=.9
    if rot is not None: o.rotation_mode='QUATERNION'; o.rotation_quaternion=rot
    if at is not None: o.location=at
    return o
def lerp(a,b,t): return a+(b-a)*t
def ring(path,rad,u,v,keel=0.0,sq=1.0):           # точка на трубе вдоль path с радиусами rad (x,y); keel - ребро спереди
    n=len(path)-1; k=min(n-1,int(v*n)); f=v*n-k; c=path[k].lerp(path[k+1],f); rx=lerp(rad[k][0],rad[k+1][0],f); ry=lerp(rad[k][1],rad[k+1][1],f)
    d=(path[k+1]-path[k]).normalized(); q=V(0,0,1).rotation_difference(d) if d.z>=0 else V(0,0,-1).rotation_difference(d)
    a=math.tau*u; s,co=math.sin(a),-math.cos(a); p=V(abs(s)**sq*(1 if s>0 else -1)*rx,abs(co)**sq*(1 if co>0 else -1)*ry,0)
    p.y-=keel*max(0,1-abs(((u+.5)%1)-.5)*9)
    return c+q@p
def tube(path,rad,m,thick=0,keel=0.0,sq=1.0,nv=24): return sheet(lambda u,v:ring(path,rad,u,v,keel,sq),72,nv,m,thick,True)
def band(z0,z1,r0,r1,m,c=V(0,0,0),dip=0.0,keel=0.0,thick=.05,tilt=None):          # пояс-лама: чуть расширяется вниз, спереди ниже
    def f(u,v):
        a=math.tau*u; rx,ry=lerp(r0[0],r1[0],v**.7),lerp(r0[1],r1[1],v**.7); fr=max(0,math.cos(a))
        p=V(math.sin(a)*rx,-math.cos(a)*ry-keel*max(0,1-abs(((u+.5)%1)-.5)*8),lerp(z0,z1,v)-dip*fr*v); return p+c
    o=sheet(f,96,8,m,thick,True)
    if tilt: o.rotation_mode='QUATERNION'; o.rotation_quaternion=tilt[0]; o.location=tilt[1]
    return o
def ball(at,r,m,s=(1,1,1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r,location=at,segments=32,ring_count=20); o=bpy.context.object; o.scale=s; return done(o,m)
def rivet(at,r=.052,m=None): return ball(at,r,m or IRON,(1,.6,1))
def box(at,s,m,rot=(0,0,0),bev=.05):
    bpy.ops.mesh.primitive_cube_add(size=1,location=at,rotation=rot); o=bpy.context.object; o.scale=s; bpy.ops.object.transform_apply(location=False,rotation=False); return done(o,m,bev)
base=None
def link(at,d,roll,size):
    global base
    if base is None:
        bpy.ops.mesh.primitive_torus_add(major_radius=.5,minor_radius=.165,major_segments=36,minor_segments=14); base=bpy.context.object
        for v in base.data.vertices: v.co.x*=1.45
        base.data.materials.append(LINK); 
        for p in base.data.polygons: p.use_smooth=True
        base.hide_render=True
    o=base.copy(); o.hide_render=False; bpy.context.collection.objects.link(o); o.rotation_mode='QUATERNION'; o.rotation_quaternion=d.to_track_quat('X','Z')@Quaternion((1,0,0),roll); o.location=at; o.scale=(size,)*3; made.append((o,LINK))
def chain(pts,size,roll0=40):
    step=size*1.08; d=0; k=0
    for a,b in zip(pts,pts[1:]):
        L=(b-a).length
        while d<=L: link(a.lerp(b,d/L),(b-a).normalized(),math.radians(roll0 if k%2 else roll0-90),size); d+=step; k+=1
        d-=L
def sag(a,b,drop,n=30): return [a.lerp(b,i/n)+V(0,0,-drop*4*(i/n)*(1-i/n)) for i in range(n+1)]
def tor(at,R,r,m,rot=(math.pi/2,0,0),s=(1,1,1)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R,minor_radius=r,location=at,rotation=rot,major_segments=64,minor_segments=16); o=bpy.context.object; o.scale=s; return done(o,m)
def cyl(at,r,h,m,rot=(0,0,0),v=96,bev=.04):
    bpy.ops.mesh.primitive_cylinder_add(radius=r,depth=h,location=at,rotation=rot,vertices=v); return done(bpy.context.object,m,bev)
def area(at,to,size,e,col):
    l=bpy.data.lights.new('l','AREA'); l.size=size; l.energy=e; l.color=col; o=bpy.data.objects.new('l',l); o.location=at; o.rotation_euler=(Vector(to)-Vector(at)).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(o)
def shoot(out,pct,ids,pitch,mid,wide,high,world=.40,spp=36):      # mid - точка в середине кадра
    w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.085,.080,.095,1); w.node_tree.nodes['Background'].inputs[1].default_value=world
    TH=math.radians(pitch); cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=max(wide,high); o=bpy.data.objects.new('c',cam); D=40; mid=Vector(mid)
    o.location=mid+V(0,-D*math.cos(TH),D*math.sin(TH)); o.rotation_euler=(math.pi/2-TH,0,0); bpy.context.collection.objects.link(o); sc.camera=o
    sc.render.engine='CYCLES'; sc.cycles.samples=int(os.environ.get('SPP',spp)); sc.cycles.use_denoising=True; sc.render.film_transparent=True; sc.render.resolution_x=round(wide*100); sc.render.resolution_y=round(high*100); sc.render.resolution_percentage=pct
    sc.view_settings.view_transform='Standard'; sc.render.image_settings.color_mode='RGBA'; sc.render.filepath=out
    if ids:
        sc.cycles.samples=1; sc.render.dither_intensity=0; sc.cycles.use_denoising=False; sc.cycles.pixel_filter_type='BOX'; sc.cycles.filter_width=.01; sc.view_settings.view_transform='Raw'; cache={}
        for i,(o,m) in enumerate(made):
            nm=m.name; k=(i*37)%251+1; g=(i//251)*20+((i*91)%200)
            e=bpy.data.materials.new('i%d'%i); e.use_nodes=True; t=e.node_tree; t.nodes.clear(); x=t.nodes.new('ShaderNodeEmission'); x.inputs[0].default_value=(k/255,g/255,1.0 if nm in FREE else 0.0,1); y=t.nodes.new('ShaderNodeOutputMaterial'); t.links.new(x.outputs[0],y.inputs[0])
            if o.data.users>1: o.data=o.data.copy()
            o.data.materials.clear(); o.data.materials.append(e)
    bpy.ops.render.render(write_still=True)
