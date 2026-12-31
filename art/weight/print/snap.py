# snap.py kit|epic|top|ball имя выход процент : снять вещь для печати
import sys, os
F=os.path.dirname(os.path.abspath(__file__))+'/'; sys.path.insert(0,F); K,N,O,P=sys.argv[1:5]
import builtins
g={'__name__':'x','__file__':F+'x.py'}
src=open(F+'forge.py').read()
if K=='kit': sys.argv=['k',N,O,P]; exec(compile(src+'\n'+open(F+'kit.py').read().replace('from forge import *',''),'kit','exec'),g)
elif K=='epic': sys.argv=['k',N,O,P]; exec(compile(src+'\n'+open(F+'kit.py').read().replace('from forge import *','').split('globals()[WHAT]()')[0]+'\n'+open(F+'epic.py').read(),'epic','exec'),g)
elif K=='top': sys.argv=['f','top',N,O,P]; exec(compile(src+'\nTALL=1\n'+open(F+'fighter.py').read().replace('from forge import *',''),'top','exec'),g)
else:
    exec(compile(src+'''
R=1.0; n=%d
if n==0: ball(V(0,0,0),R,IRON); band(.16,-.16,(1.01,1.01),(1.01,1.01),EDGE_,thick=.07) if 0 else tor(V(0,0,0),R*.985,.07,DARK,(0,math.pi/2,0))
if n==1:
    ball(V(0,0,0),R*.93,DARK)
    for k in range(6): tor(V(0,0,0),R*.93,.115,IRON,(0,math.pi/2,math.pi*k/6)) if 0 else tor(V(0,0,0),R*.93,.13,IRON,(math.pi/2,0,math.pi*k/6))
if n==2:
    ball(V(0,0,0),R*.80,IRON)
    for a,z,r in [(k*45,0,1) for k in range(8)]+[(k*60+20,.62,.78) for k in range(6)]+[(0,1,0)]:
        d=V(math.cos(math.radians(a))*r,math.sin(math.radians(a))*r,z).normalized(); bpy.ops.mesh.primitive_cone_add(radius1=.20,radius2=.01,depth=.50,location=d*.95,vertices=20); o=bpy.context.object; done(o,DARK); o.rotation_mode='QUATERNION'; o.rotation_quaternion=V(0,0,1).rotation_difference(d)
if n==3:
    cyl(V(0,0,0),R,.7,IRON,bev=.08); box(V(0,0,.36),(.34,.34,.06),DARK)
    for k in range(10): a=math.tau*k/10; box(V(math.cos(a)*.60-math.sin(a)*.12,math.sin(a)*.60+math.cos(a)*.12,.36),(.62,.07,.05),DARK,(0,0,a+.35),0)
if n==4:
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2,radius=R); o=bpy.context.object; done(o,IRON)
    for f in o.data.polygons: f.use_smooth=False
tor(V(1.12,0,0),.17,.06,DARK,(0,0,0)); shoot("%s",%s,False,90,(0,0,0),2.7,2.7)
'''%(int(N),O,P),'ball','exec'),g)
