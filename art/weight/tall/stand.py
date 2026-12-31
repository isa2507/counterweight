# stand.py man доспех шлем угол выход процент [наклон] | kit вещь выход процент [наклон] | ball n выход процент
# Боец и вещи «стоят»: камера наклонена, пол потом растягивается обратно до квадрата.
import sys, os, math
HERE=os.path.dirname(os.path.abspath(__file__))+'/'; sys.path.insert(0,HERE)
A_=sys.argv[1:]; KIND=A_[0]
if KIND=='man':
    SN,HN,ANG,OUTP,PC=int(A_[1]),int(A_[2]),float(A_[3]),A_[4],int(A_[5]); PIT=float(A_[6]) if len(A_)>6 else 60; POSE=A_[7] if len(A_)>7 else 'idle'; LOST=[int(x) for x in A_[8].split(',')] if len(A_)>8 and A_[8] else []
    STRIDE={'idle':{-1:.10,1:-.16},'run':{-1:.62,1:-.62},'throw':{-1:.42,1:-.52},'wind':{-1:-.38,1:.34},'guard':{-1:-.34,1:.30}}[POSE]
    sys.argv=['hero','suit%d'%SN,'/tmp/x','100']; __file__=HERE+'hero.py'
    src=open(HERE+'hero.py').read().split("if WHAT in SUIT: body()")[0]; exec(compile(src,'hero','exec'))
    CAPE=steel('cape',(.5,.1,.1)); PLATE_=steel('plat',(.4,.45,.5))
    def cape(run=0.0):
        def f(u,v):
            x=(u-.5)*lerp(1.45,2.25,v**.8); z=4.98-v*3.55; y=.50+(.62+run)*v+.14*math.sin(v*3.0)+(.11*math.sin(u*14+v*2)+.05*math.sin(u*6+v*4))*min(1,.2+v*1.3)
            if v>.84: z+=(.16*abs(math.sin(u*15+.5))+.08*abs(math.sin(u*37)))*(v-.84)/.16
            return V(x,y,z)
        sheet(f,80,70,CAPE,.03)
    def nape(h):                                   # затылок: ребро, назатыльник, заклёпки - сзади шлем не лысый
        back=lambda a0,a1,z0,z1,r0,r1,m,t=.05: sheet(lambda u,v:(lambda a,r:V(math.sin(a)*r,-math.cos(a)*r*1.05,lerp(z0,z1,v)))(math.radians(lerp(a0,a1,u)),lerp(r0,r1,v)),40,5,m,t)
        if h in(0,5,8):
            if h!=5: tube([V(0,.40,.70),V(0,.62,.42),V(0,.735,.05),V(0,.70,-.34)],[(.070,.055)]*4,EDGE,nv=30)
            for z in(.115,-.075): arch_b(1.95,.67,.72,z,EDGE)
            for k in range(3): back(96-k*4,264+k*4,-.28-k*.19,-.52-k*.19,.66+k*.05,.76+k*.06,IRON if k%2==0 else EDGE)
            [ball(V(math.sin(a)*.70,-math.cos(a)*.745,.02),.045,EDGE) for a in[math.radians(110+i*20) for i in range(8)]]
            if h==5:
                for i in range(4): a=.35+i*.42; dr=V(0,math.sin(a),math.cos(a)); tip(V(0,dr.y*.62,dr.z*.66),dr,.13,.50-.06*i,EDGE)
        if h==1:
            for i in range(5): a=math.radians(100+i*40); tube([V(math.sin(a)*r,-math.cos(a)*r*1.02,z) for r,z in((.10,.83),(.34,.77),(.55,.56),(.67,.28),(.70,.14))],[(.040,.034)]*5,EDGE,nv=24)
            for k in range(3): back(100-k*3,260+k*3,-.02-k*.24,-.30-k*.24,.66+k*.05,.75+k*.07,IRON if k%2==0 else EDGE)
        if h==2:
            for i in range(8): a=math.tau*(i+.5)/8; tube([V(math.sin(a)*r,-math.cos(a)*r,z) for r,z in((.36,.86),(.47,.55),(.53,.26),(.59,-.06),(.69,-.38))],[(.034,.030)]*5,EDGE,nv=24)
        if h==3:
            for q in(-1,1): tube([V(q*.03,.03,1.13),V(q*.03,.42,.62),V(0,.73,.08),V(0,.52,-.56)],[(.040,.045)]*4,EDGE,nv=22)
            for k in range(2): back(112,248,-.44-k*.22,-.72-k*.22,.62+k*.07,.72+k*.08,IRON if k else EDGE)
        if h==4:
            cyl(V(0,.60,.05),.26,.14,EDGE,(math.pi/2,0,0),40,.02); cyl(V(0,.68,.05),.20,.05,BONE,(math.pi/2,0,0),40,0); tor(V(0,.70,.05),.21,.035,BRASS,(math.pi/2,0,0)); [tube([V(math.sin(a)*.615,-math.cos(a)*.615,.44),V(math.sin(a)*.615,-math.cos(a)*.615,-.64)],[(.035,.035)]*2,EDGE,nv=6) for a in[math.radians(120+i*40) for i in range(4)]]
    def arch_b(a,r,ry,z,m,t=.034,n=15): tube([V(math.sin(math.pi-a+2*a*k/(n-1))*r,-math.cos(math.pi-a+2*a*k/(n-1))*ry,z) for k in range(n)],[(t,t)]*n,m,nv=50)
    if POSE=='idle':
        arm(-1,V(-1.02,0,4.75),V(-1.26,.10,3.86),V(-1.34,-.28,3.02),V(-1.36,-.46,2.5),0.18); arm(1,V(1.02,0,4.75),V(1.34,.10,3.92),V(1.24,-.60,3.30),V(1.10,-1.05,3.02),-0.30)
    if POSE=='wind':                               # раскручивает: правая вверх, левая вперёд
        arm(-1,V(-1.02,0,4.75),V(-1.46,-.30,4.10),V(-1.20,-1.02,3.92),V(-.86,-1.42,3.98),0.0); arm(1,V(1.02,0,4.80),V(1.80,-.10,4.86),V(2.34,-.62,5.28),V(2.52,-.84,5.62),0.0)
    if POSE=='run':
        arm(-1,V(-1.02,0,4.75),V(-1.34,-.40,4.02),V(-1.14,-1.12,3.62),V(-1.04,-1.52,3.60),0.10); arm(1,V(1.02,0,4.75),V(1.40,.46,4.00),V(1.52,.62,3.14),V(1.54,.50,2.62),-.20)
    if POSE=='guard':
        arm(-1,V(-1.02,0,4.75),V(-1.30,-.45,4.0),V(-.72,-1.15,4.35),V(-.35,-1.40,4.6),0.0); arm(1,V(1.02,0,4.75),V(1.30,-.45,4.0),V(.72,-1.15,4.35),V(.35,-1.40,4.6),0.0)
    if POSE=='throw':                              # бросок: правая вперёд, левая назад
        arm(-1,V(-1.02,0,4.75),V(-1.46,.42,4.02),V(-1.62,.30,3.20),V(-1.66,.10,2.72),0.18); arm(1,V(1.02,0,4.75),V(1.22,-.78,4.45),V(.92,-1.62,4.40),V(.80,-2.05,4.36),0.0)
    if POSE=='guard':                              # щит из трёх пластин, каждая сама по себе
        for k in range(3):
            if k in LOST: continue
            a0=math.radians(-58+k*39); a1=a0+math.radians(37); R0=1.86
            def pl(u,v,a0=a0,a1=a1,k=k):
                a=lerp(a0,a1,u); top=4.95-(.0 if k==1 else .42*abs((u if k==0 else 1-u)-1)**1.0); bot=1.05+(.0 if k==1 else .55*abs((u if k==0 else 1-u)-1)); r=R0+.10*math.sin(u*math.pi)
                return V(math.sin(a)*r,-math.cos(a)*r,lerp(top,bot,v))
            o=sheet(pl,18,26,PLATE_,.14); o['raw']=1
            for v in(.07,.93): o=sheet(lambda u,w,v=v:(lambda q:V(q.x*1.05,q.y*1.05,q.z))(pl(u,v+(w-.5)*.10)),18,4,EDGE,.05); o['raw']=1
            for u in(.16,.84):
                for v in(.07,.93): q=pl(u,v); o=ball(V(q.x*1.09,q.y*1.09,q.z),.085,DARK); o['raw']=1
    cape({'wind':.30,'throw':.45,'run':1.05}.get(POSE,0.0))
    fit(made[:])
    for p,z in LATER: chain([shape(x) for x in p],z)
    old=set(o.name for o in bpy.data.objects if o.type=='MESH')
    face(HN); nape(HN); bpy.context.view_layer.update(); T=Matrix.Translation(V(0,-.02,5.66))@Matrix.Rotation(math.radians(-12),4,'X')@Matrix.Scale(.90,4)
    for o in list(bpy.data.objects):
        if o.type=='MESH' and o.name not in old and o.parent is None: o.matrix_world=T@o.matrix_world
    bpy.context.view_layer.update(); R=Matrix.Rotation(math.radians(ANG),4,'Z')
    for o in list(bpy.data.objects):
        if o.type=='MESH' and o.parent is None: o.matrix_world=R@o.matrix_world
    MID,WIDE,HIGH,NEAR=(0,0,3.05),6.4,6.4,4.2
elif KIND=='kit':
    N,OUTP,PC=A_[1],A_[2],int(A_[3]); PIT=float(A_[4]) if len(A_)>4 else 60
    __file__=HERE+'forge.py'; exec(compile(open(HERE+'forge.py').read(),'forge','exec')); sys.argv=['k',N,OUTP,str(PC)]
    exec(compile(open(HERE+'kit.py').read().replace('from forge import *','').split('globals()[WHAT]()')[0],'kit','exec')); globals()[WHAT]()
    TURN=float(os.environ.get("TURN","0"))
    if TURN:
        bpy.context.view_layer.update(); R=Matrix.Rotation(math.radians(TURN),4,"Z")
        for o in list(bpy.data.objects):
            if o.type=="MESH" and o.parent is None: o.matrix_world=R@o.matrix_world
    UPZ=float(os.environ.get("UPZ","1"))              # выше: низкие ящики рядом со стоячим бойцом выглядят плитами
    if UPZ!=1:
        bpy.context.view_layer.update(); R=Matrix.Diagonal((1,1,UPZ,1))
        for o in list(bpy.data.objects):
            if o.type=="MESH" and o.parent is None: o.matrix_world=R@o.matrix_world
    MID,WIDE,HIGH,NEAR=(0,0,.45),float(os.environ.get("SPAN","3.4")),float(os.environ.get("SPAN","3.4")),2.4
bpy.context.view_layer.update()
def snap(out,pct,pitch,mid,wide,high,near):
    w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; bg=w.node_tree.nodes['Background']; bg.inputs[0].default_value=(1,1,1,1); bg.inputs[1].default_value=.42
    TH=math.radians(pitch); cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=max(wide,high); o=bpy.data.objects.new('c',cam); D=40; mid=Vector(mid)
    o.location=mid+V(0,-D*math.cos(TH),D*math.sin(TH)); o.rotation_euler=(math.pi/2-TH,0,0); bpy.context.collection.objects.link(o); sc.camera=o
    for l in [x for x in bpy.data.objects if x.type=='LIGHT']: bpy.data.objects.remove(l)
    l=bpy.data.lights.new('s','SUN'); l.energy=2.9; l.angle=.05; q=bpy.data.objects.new('s',l); q.rotation_euler=V(.66,.10,-.80).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(q)
    sc.render.engine='CYCLES'; sc.cycles.samples=8; sc.cycles.use_denoising=True; sc.cycles.max_bounces=2; sc.render.film_transparent=True; sc.render.resolution_x=round(wide*100); sc.render.resolution_y=round(high*100); sc.render.resolution_percentage=pct
    sc.view_settings.view_transform='Standard'; sc.render.image_settings.color_mode='RGBA'; sc.render.image_settings.color_depth='8'
    clay=bpy.data.materials.new('clay'); clay.use_nodes=True; b=clay.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(.8,.8,.8,1); b.inputs['Roughness'].default_value=.5; vl=sc.view_layers[0]; vl.material_override=clay
    sc.render.filepath=out+'_c.png'; bpy.ops.render.render(write_still=True)
    sc.cycles.samples=1; sc.render.dither_intensity=0; sc.cycles.use_denoising=False; sc.cycles.pixel_filter_type='BOX'; sc.cycles.filter_width=.01; sc.view_settings.view_transform='Raw'
    d=bpy.data.materials.new('d'); d.use_nodes=True; t=d.node_tree; t.nodes.clear(); e=t.nodes.new('ShaderNodeEmission'); y=t.nodes.new('ShaderNodeOutputMaterial'); t.links.new(e.outputs[0],y.inputs[0]); g=t.nodes.new('ShaderNodeCameraData'); r=t.nodes.new('ShaderNodeMapRange'); r.inputs['From Min'].default_value=D+near; r.inputs['From Max'].default_value=D-near; t.links.new(g.outputs['View Z Depth'],r.inputs[0]); t.links.new(r.outputs[0],e.inputs[0])
    vl.material_override=d; sc.render.filepath=out+'_d.png'; bpy.ops.render.render(write_still=True); vl.material_override=None
    names=sorted({m.name for o,m in made}); open(out+'.txt','w').write('\n'.join('%s %f %f %f %f'%(n,*tint_of(bpy.data.materials[n])[0],tint_of(bpy.data.materials[n])[1]) for n in names))
    for i,(o,m) in enumerate(list(made)):
        i=o.get('gid',i); k=(i*37)%251+1; g=(i//251)*20+((i*91)%200)
        if o.data.users>1: o.data=o.data.copy()
        o.data.materials.clear(); o.data.materials.append(em((k/255,g/255,(names.index(m.name)*8+4)/255)))
    sc.render.filepath=out+'_i.png'; bpy.ops.render.render(write_still=True)
snap(OUTP,PC,PIT,MID,WIDE,HIGH,NEAR)
