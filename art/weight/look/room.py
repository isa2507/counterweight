# room.py станки.png глубина.png выход.png точек : пол цеха, свет с настоящими тенями по высоте станков, всё вместе
import sys,numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import gaussian_filter as G, zoom, map_coordinates as MC
M,D,OUT,N=sys.argv[1],sys.argv[2],sys.argv[3],int(sys.argv[4]); CW,CH=18,11; X0,Y0=16,9; rs=np.random.RandomState(5)
W,H=CW*N,CH*N
def noise(s,seed=0):
    r=np.random.RandomState(seed); k=max(1,s*N/2); a=zoom(r.rand(int(H/k)+4,int(W/k)+4),k,order=3)[:H,:W]; return (a-a.mean())/a.std()
n1,n2,n3=noise(6,1),noise(1.2,2),noise(.25,3)
# плиты разной величины, а не клетки
im=Image.new('L',(W,H),0); d=ImageDraw.Draw(im); tone=np.zeros((H,W),np.float32)
cols=[0,3.5,6.5,10.5,14,18]; y=0; slabs=[]
for r,h in enumerate((2.5,2.5,3,3)):
    xs=[0]+[c+(.9 if r%2 else -.6) for c in cols[1:-1]]+[18]
    for a,b in zip(xs,xs[1:]):
        slabs.append((a,y,b,y+h)); tone[int(y*N):int((y+h)*N),int(a*N):int(b*N)]=rs.uniform(-1,1)
    y+=h
for a,t,b,u in slabs: d.rectangle([a*N,t*N,b*N,u*N],outline=255,width=max(2,N//32))
seam=np.asarray(im)/255.; seam=MC(seam,np.mgrid[0:H,0:W]+np.stack([n3,n2])*N*.010,order=1)
rgb=np.array((84,84,90.))+(tone*6+n1*4+n2*2.2+n3*1.5)[...,None]*np.array((1,.97,.92))
# выцветшая разметка проходов
pt=Image.new('L',(W,H),0); d=ImageDraw.Draw(pt); w=.10
def line(x0,y0,x1,y1): d.rectangle([(min(x0,x1)-X0-w/2)*N,(min(y0,y1)-Y0-w/2)*N,(max(x0,x1)-X0+w/2)*N,(max(y0,y1)-Y0+w/2)*N],fill=255)
line(16,12.9+.95,20.2,12.9+.95); line(20.2,13.85,20.2,15.6); line(16,15.6,20.2,15.6); line(21.9,12.1,28.3,12.1); line(28.3,12.1,28.3,13.9); line(28.3,13.9,34,13.9)
d.ellipse([(24.5-2.6-X0)*N,(15.0-2.6-Y0)*N,(24.5+2.6-X0)*N,(15.0+2.6-Y0)*N],outline=255,width=int(.09*N))
paint=np.asarray(pt)/255.*((n3*.6+n2+.55)>0)
rgb=rgb*(1-paint[...,None]*.34)+np.array((186,178,160))*paint[...,None]*.34
# масло, потёртости, штрих у швов
oil=np.clip((noise(1.6,8)*.9+noise(.5,9)*.22-1.55)*3,0,1); rgb*=(1-.30*oil)[...,None]
yy,xx=np.mgrid[0:H,0:W]; ph=(xx*.42+yy*.91)/(N*.075)+n3*.10; tri=np.abs(ph%1-.5)*2; near=G(seam,N*.10); near/=near.max()
rgb[(tri<near*.9-.22)&(n2>.15)]*=.70
rgb*=(1-.72*np.clip(seam*1.3,0,1))[...,None]; rgb+=(np.roll(seam,(N//40+2),(0))*(1-seam))[...,None]*13
for a,t,b,u in slabs:                              # болты по углам плит
    for x in(a+.2,b-.2):
        for v in(t+.2,u-.2): q=np.hypot(xx-x*N,yy-v*N)/N; rgb[q<.055]*=.45; rgb[(q<.055)&(xx-x*N+yy-v*N<-N*.02)]+=40
m=np.asarray(Image.open(M).convert('RGBA').resize((W,H),Image.LANCZOS)).astype(np.float32); a=m[...,3:]/255
# ---- свет: луч от точки к лампе идёт над картой высот
q=36; h,w_=CH*q,CW*q; z=(np.asarray(Image.open(D).convert('L').resize((w_,h),Image.BOX)).astype(np.float32)/255*6-3)/2; z[z<.05]=0      # высота в клетках
gy,gx=np.mgrid[0:h,0:w_].astype(np.float32); light=np.zeros((h,w_,3),np.float32)+np.array((.30,.33,.42))
#        x     y     высота сила  радиус цвет
LAMPS=[(24.6,14.3,3.2,1.12,5.6,(1.0,.97,.90)),(31.2,15.4,3.0,.70,4.0,(.94,.96,1.0)),(19.0,15.3,3.0,.50,3.8,(.94,.96,1.0)),
       (19.0,13.0,.75,1.55,1.9,(1.0,.42,.14)),(30.3,12.7,1.25,.70,1.3,(1.0,.46,.18)),(22.2,10.9,.9,.35,1.0,(1.0,.45,.18))]
for X,Y,hh,p,R,c in LAMPS:
    k=0
    for s in range(8):
        aa=s*np.pi/4; lx=(X-X0+.16*np.cos(aa))*q; ly=(Y-Y0+.16*np.sin(aa))*q; on=np.ones((h,w_),np.float32)
        for t in np.linspace(.03,.97,44):
            zz=MC(z,[gy+(ly-gy)*t,gx+(lx-gx)*t],order=1,mode='nearest'); on*=(zz<=z+(hh-z)*t+.05)
        k=k+on/8
    r=np.hypot(gx-(X-X0)*q,gy-(Y-Y0)*q)/q; fall=1/(1+(r/R*1.5)**2)*np.clip(1.6-r/R*.55,0,1); light+=(G(k,1.2)*fall*p)[...,None]*np.array(c)
L=np.stack([zoom(light[...,i],(H/h,W/w_),order=1) for i in range(3)],-1)
lab=m[...,:3]; glow=(lab[...,0]>225)&(lab[...,1]>95)&(lab[...,1]<165)&(lab[...,2]<80)
ao=G((z>.05).astype(np.float32),q*.13); ao=zoom(ao,(H/h,W/w_),order=1)[...,None]
out=rgb*(1-.45*ao)*(1-a)+lab*a; out=out*L*1.02
out=np.where(glow[...,None],np.array((255,150,58.)),out)
bl=G(glow.astype(np.float32),N*.28)[...,None]*1.1+G(glow.astype(np.float32),N*.07)[...,None]*.35; out=out+bl*np.array((255,104,34.))*.55
Image.fromarray(out.clip(0,255).astype('u1')).save(OUT); Image.fromarray((light*120).clip(0,255).astype('u1')).save(OUT[:-4]+'_svet.png')
