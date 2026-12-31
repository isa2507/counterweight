# tall.py часть папка процент: одна часть бойца со всех шестнадцати сторон, за один запуск. Боец «стоит»: камера под 60 градусов.
# части: legs suit0..4 armL armR helm0..8 cape flap plate   ->  <часть>_<поза>_<сторона>_{c,d,i[,u]}.png и .txt с краской и местом в кадре
import sys, os, math, json, time
HERE=os.path.dirname(os.path.abspath(__file__))+'/'; sys.path.insert(0,HERE)
A_=sys.argv[1:]; WHAT_,OUTD,PC=A_[0],A_[1].rstrip('/')+'/',int(A_[2]); ONLY=A_[3].split(',') if len(A_)>3 and A_[3] else None; DIRS=[int(x) for x in A_[4].split(',')] if len(A_)>4 else range(16)
os.makedirs(OUTD,exist_ok=True); PIT=60.0; TH=math.radians(PIT); ZM=3.2; WIDE=8.4; D=40; NEAR=4.6; HI=1/math.sin(TH)
SUITN=int(WHAT_[4:]) if WHAT_.startswith('suit') else 0
sys.argv=['hero','suit%d'%SUITN,'/tmp/x','100']; __file__=HERE+'hero.py'
def step_of(q):                                     # нога: таз, колено, щиколотка, подошва, наклон стопы. POSE_ задаёт кадр
    y,lift,pt,drop=FRAME[q]; hip=V(q*.44,.02,3.12-drop); ank=V(q*.72,.04+y,.44+lift); L1,L2=1.225,1.505
    dy,dz=ank.y-hip.y,ank.z-hip.z; R_=min(L1+L2-.004,math.hypot(dy,dz)); a=math.acos(max(-1,min(1,(L1*L1+R_*R_-L2*L2)/(2*L1*R_)))); t=math.atan2(dz,dy)-a; knee=V(q*.60,hip.y+math.cos(t)*L1,hip.z+math.sin(t)*L1)
    if math.hypot(dy,dz)>L1+L2-.004: k=(L1+L2-.004)/math.hypot(dy,dz); ank=V(ank.x,hip.y+dy*k,hip.z+dz*k)
    return hip,knee,ank,V(ank.x,ank.y,ank.z-.44),pt
FRAME={-1:(0,0,0,0),1:(0,0,0,0)}
src=open(HERE+'hero.py').read().split("if WHAT in SUIT: body()")[0]
src=src.replace("open(HERE+'fighter.py').read()","open(HERE+'fighter.py').read().replace('body.py','body_t.py').replace('leg(-1); leg(1)','pass').replace(\"if 'torso' in PARTS: torso()\",'BUILD=0')")
cut_=src.index("exec(compile(src,'fighter','exec'))")
src=src[:cut_]+"src=src.split('BUILD=0')[0]+'HELD_=1\\n'+src[src.index('IVORY=steel'):]\n"+src[cut_:]
exec(compile(src,'hero','exec'))
OUTD=A_[1].rstrip('/')+'/'
CAPE=steel('cape',(.5,.1,.1)); PLATE_=steel('plat',(.4,.45,.5))
def cape(run=0.0):
    N_=(80,70)
    def f(u,v):
        x=(u-.5)*lerp(1.45,2.25,v**.8); z=4.98-v*3.55+run*.62*v*v; y=.50+(.62+run*1.25)*v+.14*math.sin(v*3.0)+(.11*math.sin(u*14+v*2)+.05*math.sin(u*6+v*4))*min(1,.2+v*1.3)
        if v>.84: z+=(.16*abs(math.sin(u*15+.5))+.08*abs(math.sin(u*37)))*(v-.84)/.16
        return V(x,y,z)
    o=sheet(f,N_[0],N_[1],CAPE,.03); at=o.data.color_attributes.new('uv','FLOAT_COLOR','POINT')
    for j in range(N_[1]):
        for i in range(N_[0]): at.data[j*N_[0]+i].color=(i/(N_[0]-1),j/(N_[1]-1),0,1)
    return o
exec(compile(open(HERE+'stand.py').read().split("    def nape(h):")[1].join(["def nape(h):",""]).split("    if POSE=='idle':")[0].replace('\n    ','\n'),'nape','exec'))
ARMS={'idle':{-1:((-1.26,.10,3.86),(-1.34,-.28,3.02),(-1.36,-.46,2.5),.18),1:((1.34,.10,3.92),(1.24,-.60,3.30),(1.10,-1.05,3.02),-.30)},
 'fwd':{q:((q*1.34,-.40,4.02),(q*1.14,-1.12,3.62),(q*1.04,-1.52,3.60),-q*.10) for q in(-1,1)},
 'back':{q:((q*1.40,.46,4.00),(q*1.52,.62,3.14),(q*1.54,.50,2.62),-q*.20) for q in(-1,1)},
 'wind':{-1:((-1.46,-.30,4.10),(-1.20,-1.02,3.92),(-.86,-1.42,3.98),0),1:((1.66,-.06,5.20),(2.02,-.34,6.02),(2.12,-.44,6.5),0)},
 'throw':{-1:((-1.46,.42,4.02),(-1.62,.30,3.20),(-1.66,.10,2.72),.18),1:((1.22,-.78,4.45),(.92,-1.62,4.40),(.80,-2.05,4.36),0)},
 'guard':{q:((q*1.30,-.45,4.0),(q*.72,-1.15,4.35),(q*.35,-1.40,4.6),0) for q in(-1,1)},
 'open':{q:((q*1.72,.16,4.42),(q*2.24,-.16,4.02),(q*2.52,-.32,3.92),0) for q in(-1,1)}}
def run_frame(k,n=8,S=.74):
    out={}
    for q in(-1,1):
        t=(k/n+(0 if q<0 else .5))%1; drop=.13-.07*math.cos(4*math.pi*t)
        if t<.5: u=t/.5; y=lerp(-S,S,u); out[q]=(y,max(0,u-.72)*.62,max(0,u-.62)*1.5,drop)
        else: u=(t-.5)/.5; e=u*u*(3-2*u); out[q]=(lerp(S,-S,e),.17+.62*math.sin(math.pi*min(1,u*1.02))**1.0-.17*u,lerp(.60,-.22,u),drop)
    return out
FR={'idle':{-1:(.10,0,0,.02),1:(-.16,0,0,.02)},'brace':{-1:(-.42,0,0,.10),1:(.40,0,0,.10)},'dash':{-1:(-1.05,.10,-.25,.46),1:(1.18,.16,.62,.46)}}
for k in range(8): FR['run%d'%k]=run_frame(k)
def head(h):
    old=set(o.name for o in bpy.data.objects if o.type=='MESH'); face(h); nape(h); bpy.context.view_layer.update(); T=Matrix.Translation(V(0,-.02,5.66))@Matrix.Rotation(math.radians(-12),4,'X')@Matrix.Scale(.90,4)
    for o in list(bpy.data.objects):
        if o.type=='MESH' and o.name not in old and o.parent is None: o.matrix_world=T@o.matrix_world
    bpy.context.view_layer.update()
def plate(k):
    a0=math.radians(-58+k*39); a1=a0+math.radians(37); R0=1.86
    def pl(u,v):
        a=lerp(a0,a1,u); top=4.95-(.0 if k==1 else .42*abs((u if k==0 else 1-u)-1)); bot=1.05+(.0 if k==1 else .55*abs((u if k==0 else 1-u)-1)); r=R0+.10*math.sin(u*math.pi); return V(math.sin(a)*r,-math.cos(a)*r,lerp(top,bot,v))
    o=sheet(pl,18,26,PLATE_,.14); o['raw']=1
    for v in(.07,.93): o=sheet(lambda u,w,v=v:(lambda q:V(q.x*1.05,q.y*1.05,q.z))(pl(u,v+(w-.5)*.10)),18,4,EDGE,.05); o['raw']=1
    for u in(.16,.84):
        for v in(.07,.93): q=pl(u,v); o=ball(V(q.x*1.09,q.y*1.09,q.z),.085,DARK); o['raw']=1
def clear():
    global base; made.clear(); LATER.clear()
    for o in list(bpy.data.objects):
        if o.type in('MESH','EMPTY'): bpy.data.objects.remove(o,do_unlink=True)
    globals()['base']=None
def finish(): 
    fit(made[:])
    for p,z in LATER: chain([shape(x) for x in p],z)
    bpy.context.view_layer.update()
SUITS={0:lambda:(pauldron(-1),pauldron(1)),1:lambda:(cap(-1),cap(1),boiler()),2:coils,3:lambda:(pauldron(-1),apron()),4:anvil}
def pad(n,q):                                        # наплечник отдельно: рука проходит под ним
    if n==0 or (n==3 and q<0): pauldron(q)
    elif n==1: cap(q)
    elif n==2:
        ax=V(q*.72,-.08,1).normalized(); d=V(0,0,1).rotation_difference(ax); c=V(q*.95,0,4.58); ell(c,(.52,.56,.54),ax,.5,95,LEATHER,.05)
        for h,r in((.34,.40),(.13,.56),(-.09,.60)): links([c+d@V(math.cos(a*math.tau/40)*r,math.sin(a*math.tau/40)*r*1.05,h) for a in range(41)],.205)
    elif n==3:                                      # у кочегара справа простой ремень: одна лама поверх кожи
        c=V(q*.94,0,4.62); ax=V(q*.62,-.10,1); ell(c,(.55,.59,.55),ax,.5,92,LEATHER,.05); ell(c,(.575,.615,.575),ax,34,58,EDGE,.05)
    elif n==4 and q<0:
        c=V(q*1.16,-.04,5.30); r=(0,-.20,0); box(c+V(.03,0,-.36),(.74,.62,.36),DARK,r,.06); box(c+V(0,0,-.02),(1.30,.74,.40),IRON,r,.05); tip(c+V(-.60,0,-.10),V(-1,0,-.16),.20,.62,IRON); box(c+V(-.02,0,.20),(1.20,.64,.03),EDGE,r,.01); box(c+V(.36,-.10,.30),(.16,.16,.03),SKIN,r,.0)
        ell(V(q*.94,0,4.60),(.58,.62,.58),V(q*.62,-.10,1),45,96,IRON,.055,.06,lip=.03)
    elif n==4:
        ax=V(q*.62,-.10,1); c=V(q*.94,0,4.62)
        for a,b in((18,40),(48,66),(74,90)): ell(c,(.56,.60,.56),ax,a,b,LEATHER,.05)
        ell(c,(.57,.61,.57),ax,.5,15,EDGE,.05)
def chest_():                                       # крест из цепей
    for q in(-1,1): links([front(lerp(q*.70,-q*.80,t/24),lerp(5.02,3.86,t/24),.06+(.10 if q>0 else 0)) for t in range(25)],.215)
    tor(V(0,-.96,4.43),.17,.05,EDGE)
def raised(q,deg=34):                               # рука с ядром поднята: наплечник идёт за ней
    j=shape(V(q*1.02,0,4.75)); bpy.context.view_layer.update(); T=Matrix.Translation(j+V(q*.04,0,.16))@Matrix.Rotation(math.radians(-q*deg),4,'Y')@Matrix.Translation(-j)
    for o in bpy.data.objects:
        if o.type=='MESH' and o.parent is None: o.matrix_world=T@o.matrix_world
JOBS={}
if WHAT_.startswith('body'): JOBS={'0':lambda:(torso(),skirt(),{0:lambda:None,1:boiler,2:chest_,3:apron}[int(WHAT_[4:])](),finish())}
elif WHAT_.startswith('pad'):
    n_=int(WHAT_[3]); q_=-1 if WHAT_[4]=='L' else 1; JOBS={'0':lambda:(pad(n_,q_),finish())}
    if q_>0: JOBS['1']=lambda:(pad(n_,q_),finish(),raised(q_))
elif WHAT_=='legs':
    def legs_(n): FRAME.update(FR[n]); leg(-1); leg(1); finish()
    JOBS={n:(lambda n=n:legs_(n)) for n in FR}
elif WHAT_.startswith('suit'): JOBS={'0':lambda:(torso(),skirt(),SUITS[SUITN](),finish())}
elif WHAT_ in('armL','armR'):
    q_=-1 if WHAT_=='armL' else 1
    def arm_(n): e,w,f,a=ARMS[n][q_]; arm(q_,V(q_*1.02,0,4.75),V(*e),V(*w),V(*f),a); finish()
    JOBS={n:(lambda n=n:arm_(n)) for n in ARMS}
elif WHAT_.startswith('helm'): JOBS={'0':lambda:head(int(WHAT_[4:]))}
elif WHAT_=='cape': JOBS={str(i):(lambda r=r:(cape(r),finish())) for i,r in enumerate((0.0,.36,1.0))}
elif WHAT_=='flap': JOBS={'0':lambda:(cloth(),finish())}
elif WHAT_=='plate': JOBS={str(k):(lambda k=k:(plate(k),finish())) for k in range(3)}
SHADE=dict(head=((0,-.05,5.70),(.64,.66,.70)),chest=((0,-.03,4.35),(1.02,.66,.95)),lap=((0,-.02,3.55),(.80,.58,.40)),sl=((-1.02,0,4.80),(.56,.60,.52)),sr=((1.02,0,4.80),(.56,.60,.52)))
CAST='chest lap sl sr'.split() if WHAT_ in('legs','flap') else ['head'] if WHAT_.startswith('suit') else 'head sl sr'.split() if WHAT_.startswith('body') else ['head'] if WHAT_.startswith('pad') else 'head sl sr chest'.split() if WHAT_=='cape' else ['head'] if WHAT_ in('armL','armR') else []
def casters():
    for k in CAST:
        at,sz=SHADE[k]; o=ball(V(*at),1,DARK,sz); made.pop(); o.visible_camera=False; bake([o],'head' if k=='head' else 'body')
# ---------- фигура: коренастый боец. Точки готовой детали переезжают по одному правилу, поэтому стыки частей не расходятся
import numpy as np
F_=dict(wide=1.22,deep=1.16,leg=.54,trunk=.90,head=1.44,pad=1.12,cape=1.25); F_.update(json.loads(os.environ.get('FIG','{}')))
Z0=.62; Z1=Z0+(3.10-Z0)*F_['leg']; Z2=Z1+2.0*F_['trunk']
def up_(z): return np.where(z<Z0,z,np.where(z<3.10,Z0+(z-Z0)*F_['leg'],np.where(z<5.10,Z1+(z-3.10)*F_['trunk'],Z2+(z-5.10)*1.0)))
def warp(P,kind):
    P=P.copy()
    if kind=='head':                                  # шлем растёт целиком, круглое остаётся круглым; сидит на том же воротнике
        c=np.array((0,-.02,5.10)); P=(P-c)*F_['head']+np.array((0,-.02*F_['deep'],Z2-.06)); return P
    x,y,z=P[:,0],P[:,1],P[:,2]; k=F_['wide']*(F_['cape'] if kind=='cape' else 1); foot=np.clip((Z0+.5-z)/.5,0,1)*.10       # ступни чуть крупнее
    P[:,0]=x*k+np.sign(x)*(np.abs(x)-.72)*foot; P[:,1]=y*F_['deep']*(1+foot); P[:,2]=up_(z)
    if kind.startswith('pad'):
        q=-1 if kind=='padL' else 1; c=np.array((q*1.0*F_['wide'],0,float(up_(np.array(4.70))))); P=(P-c)*F_['pad']+c+np.array((q*.05,0,.04))
    return P
KIND='head' if WHAT_.startswith('helm') else 'cape' if WHAT_=='cape' else WHAT_[0:3]+WHAT_[4] if WHAT_.startswith('pad') else 'body'
def bake(objs,kind):
    bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get(); new=[]
    for o in objs: new.append((o,bpy.data.meshes.new_from_object(o.evaluated_get(dg),preserve_all_data_layers=True,depsgraph=dg),np.array(o.matrix_world)))
    for o,me,M in new:
        n=len(me.vertices); P=np.empty(n*3,np.float32); me.vertices.foreach_get('co',P); P=P.reshape(-1,3).astype(np.float64)@M[:3,:3].T+M[:3,3]; me.vertices.foreach_set('co',warp(P,kind).astype(np.float32).ravel())
        if np.linalg.det(M[:3,:3])<0: me.flip_normals()
        o.modifiers.clear(); o.parent=None; o.data=me; o.matrix_world=Matrix.Identity(4); me.update()
    bpy.context.view_layer.update()
# ---------- съёмка
for l in [x for x in bpy.data.objects if x.type=='LIGHT']: bpy.data.objects.remove(l)
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; bg=w.node_tree.nodes['Background']; bg.inputs[0].default_value=(1,1,1,1); bg.inputs[1].default_value=.42
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=WIDE; co=bpy.data.objects.new('c',cam); co.location=V(0,0,ZM)+V(0,-D*math.cos(TH),D*math.sin(TH)); co.rotation_euler=(math.pi/2-TH,0,0); bpy.context.collection.objects.link(co); sc.camera=co
l=bpy.data.lights.new('s','SUN'); l.energy=2.9; l.angle=.05; sun=bpy.data.objects.new('s',l); sun.rotation_euler=V(.66,.10,-.80).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(sun)
r=sc.render; r.engine='CYCLES'; sc.cycles.max_bounces=2; r.film_transparent=True; r.resolution_x=r.resolution_y=round(WIDE*100); r.resolution_percentage=PC; r.image_settings.color_mode='RGBA'; r.image_settings.color_depth='8'; r.image_settings.compression=15; r.use_border=True; r.use_crop_to_border=True; r.use_persistent_data=True
NPX=round(WIDE*PC); vl=sc.view_layers[0]
clay=bpy.data.materials.new('clay'); clay.use_nodes=True; b=clay.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(.8,.8,.8,1); b.inputs['Roughness'].default_value=.5
dm=bpy.data.materials.new('d'); dm.use_nodes=True; t=dm.node_tree; t.nodes.clear(); e=t.nodes.new('ShaderNodeEmission'); y=t.nodes.new('ShaderNodeOutputMaterial'); t.links.new(e.outputs[0],y.inputs[0]); g=t.nodes.new('ShaderNodeCameraData'); rr=t.nodes.new('ShaderNodeMapRange'); rr.inputs['From Min'].default_value=D+NEAR; rr.inputs['From Max'].default_value=D-NEAR; t.links.new(g.outputs['View Z Depth'],rr.inputs[0]); t.links.new(rr.outputs[0],e.inputs[0])
um=bpy.data.materials.new('u'); um.use_nodes=True; t=um.node_tree; t.nodes.clear(); e=t.nodes.new('ShaderNodeEmission'); y=t.nodes.new('ShaderNodeOutputMaterial'); t.links.new(e.outputs[0],y.inputs[0]); at=t.nodes.new('ShaderNodeAttribute'); at.attribute_name='uv'; t.links.new(at.outputs['Color'],e.inputs[0])
def pass_(path,ov,spp,noise,view):
    vl.material_override=ov; sc.cycles.samples=spp; sc.cycles.use_denoising=noise; r.dither_intensity=1.0 if noise else 0; sc.cycles.pixel_filter_type='BLACKMAN_HARRIS' if noise else 'BOX'; sc.cycles.filter_width=1.5 if noise else .01; sc.view_settings.view_transform=view; r.filepath=path; bpy.ops.render.render(write_still=True)
for name,job in JOBS.items():
    if ONLY and name not in ONLY: continue
    todo=[d for d in DIRS if not os.path.exists(OUTD+'%s_%s_%02d.json'%(WHAT_,name,d))]
    if not todo: continue
    t0=time.time(); clear(); job(); bake([o for o,_ in made],KIND)
    names=sorted({m.name for o,m in made}); mats=[(n,*tint_of(bpy.data.materials[n])[0],tint_of(bpy.data.materials[n])[1]) for n in names]
    for i,(o,m) in enumerate(list(made)):
        i=o.get('gid',i); k=(i*37)%251+1; g=(i//251)*20+((i*91)%200)
        if o.data.users>1: o.data=o.data.copy()
        o.data.materials.clear(); o.data.materials.append(em((k/255,g/255,(names.index(m.name)*8+4)/255)))
    casters(); bpy.context.view_layer.update()
    root=bpy.data.objects.new('root',None); bpy.context.collection.objects.link(root); vis=[o for o in bpy.data.objects if o.type=='MESH' and not o.hide_render and o.visible_camera]
    dg=bpy.context.evaluated_depsgraph_get(); pts=[]
    for o in vis:
        ev=o.evaluated_get(dg); M=ev.matrix_world; pts+= [M@Vector(c) for c in ev.bound_box]
    for o in [o for o in bpy.data.objects if o.type=='MESH' and o.parent is None]: o.parent=root
    for d in todo:
        a=math.radians(90-d*22.5); root.rotation_euler=(0,0,a); R=Matrix.Rotation(a,3,'Z'); X=[]; Y=[]
        for p in pts: q=R@p; X.append(q.x); Y.append(q.y*math.sin(TH)+(q.z-ZM)*math.cos(TH))
        gap_=.06; x0,x1,y0,y1=[round((v/WIDE+.5)*NPX) for v in(min(X)-gap_,max(X)+gap_,min(Y)-gap_,max(Y)+gap_)]; x0,y0=max(0,x0),max(0,y0); x1,y1=min(NPX,x1),min(NPX,y1)
        r.border_min_x,r.border_max_x,r.border_min_y,r.border_max_y=x0/NPX,x1/NPX,y0/NPX,y1/NPX; f=OUTD+'%s_%s_%02d'%(WHAT_,name,d)
        pass_(f+'_c.png',clay,8,True,'Standard'); pass_(f+'_d.png',dm,1,False,'Raw'); pass_(f+'_i.png',None,1,False,'Raw')
        if WHAT_=='cape': pass_(f+'_u.png',um,1,False,'Raw')
        json.dump(dict(x=x0,y=NPX-y1,w=x1-x0,h=y1-y0,n=NPX,pc=PC,zm=ZM,mats=mats),open(f+'.json','w'))
    print('готово',WHAT_,name,len(todo),'сторон за %.1f с'%(time.time()-t0),flush=True)
