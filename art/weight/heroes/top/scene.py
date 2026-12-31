import json,math,fit; from PIL import Image,ImageDraw,ImageFont
S='st/'; Q=2; o=lambda n:Image.open(S+'n80_%s.png'%n).convert('RGBA').resize((1920*Q,1080*Q),Image.LANCZOS)
B=o('floor'); B.alpha_composite(o('blocks')); CELL=114.56*Q
G=lambda x,y:((x-17.003)*CELL,(y-8.999)*CELL)
T=[(74,163,255),(222,206,80),(70,190,128),(180,135,242),(228,224,216),(233,134,196)]
Y=dict(diver=75,ringer=-28,clock=42,convict=88,saw=-107); PS=1.56
import sys; H=float(sys.argv[1]) if len(sys.argv)>1 else 1.56          # рост в клетках вместе с шапкой
F=[('diver','b_mine',(23.1,13.9),(25.25,13.75),0,4),('ringer','b_bell',(28.4,11.9),(27.45,13.7),1,4),('clock','b_clock',(19.3,11.4),(20.75,13.0),2,3),('saw','b_saw',(31.2,14.5),(29.25,13.85),3,2),('convict','b_convict',(19.0,16.75),(21.1,16.7),4,5)]
HOT=('b_bell',)
import numpy as np
def sh(x,y,rx,ry):
    X0,Y0,WX,HY=int(x-rx*1.2),int(y-ry*1.6),int(rx*4),int(ry*3.2); yy,xx=np.mgrid[0:HY,0:WX].astype(float); xx+=X0-x; yy+=Y0-y; m=((xx/rx)**2+(yy/ry)**2)<1; far=(xx-rx*.75)/(rx*1.25); m2=(((xx-rx*.75)/(rx*1.15))**2+(yy/(ry*.92))**2<1)&(np.abs(((yy+xx*.12)/(6.2*Q))%1-.5)*2>far.clip(0,1)*1.05)
    L=Image.fromarray(np.dstack([np.full(m.shape,20.),np.full(m.shape,11.),np.full(m.shape,12.),(m|m2)*150.]).astype('u1')); B.alpha_composite(L.crop((max(0,-X0),0,WX,HY)),(max(0,X0),max(0,Y0)))
d=ImageDraw.Draw(B)
for n,b,m,c,t,hp in F:
    x,y=G(*m); sh(x+.10*CELL,y+.10*CELL,.46*CELL,.40*CELL);
    if t==0: L=Image.new('RGBA',B.size); q=ImageDraw.Draw(L); r=.66*CELL; q.ellipse((x-r,y-r,x+r,y+r),outline=(22,17,17,255),width=6*Q); q.ellipse((x-r+2*Q,y-r+2*Q,x+r-2*Q,y+r-2*Q),outline=(238,228,204,255),width=2*Q+1); B.alpha_composite(L)
# всё стоячее по порядку сверху вниз
J=[]
for f in F: J+= [(f[2][1],'m',f),(f[3][1]+.1,'b',f)]
for y_,k,(n,b,m,c,t,hp) in sorted(J,key=lambda a:a[1]):
    if k=='b':
        x,y=G(*c); sh(x+.10*CELL,y+.10*CELL,.32*CELL,.28*CELL); mx,my=G(*m); L_=math.hypot(x-mx,y-my); ux,uy=(x-mx)/L_,(y-my)/L_; w_=math.radians(Y[n]); hx,hy=.44*math.cos(w_)+PS*math.sin(w_),-.44*math.sin(w_)+PS*math.cos(w_); u_=2.02*CELL/4.4; ax,ay=mx+hx*u_,my+hy*u_*.96; L_=math.hypot(x-ax,y-ay); ux,uy=(x-ax)/L_,(y-ay)/L_; bx,by=x-ux*.43*CELL,y-uy*.43*CELL; N=max(3,round((L_-.43*CELL)/(12.5*Q))); d=ImageDraw.Draw(B)
        for i in range(N):
            u=(i+.5)/N; px,py=ax+(bx-ax)*u,ay+(by-ay)*u+math.sin(u*math.pi)*.06*CELL; r=(9 if i%2 else 7)*Q; w=(5 if i%2 else 9)*Q; d.ellipse((px-r-2*Q,py-w*.8-2*Q,px+r+2*Q,py+w*.8+2*Q),fill=(22,17,17,255)); d.ellipse((px-r,py-w*.8,px+r,py+w*.8),fill=(150,146,146,255)); d.ellipse((px-r*.45,py-w*.3,px+r*.45,py+w*.3),fill=(22,17,17,255))
        im=Image.open('r/%s%s.png'%(b,'_hot' if b in HOT else '')); z,ox,oy=fit.ball(b); im=im.resize((round(z*CELL),)*2,Image.LANCZOS); B.alpha_composite(im,(round(x-ox*z*CELL),round(y-oy*z*CELL)))
    else:
        x,y=G(*m); im=Image.open('r/%s.png'%n); im=im.resize((round(2.02*CELL),)*2,Image.LANCZOS); N=im.size[0]; foot=.5; B.alpha_composite(im,(round(x-N/2),round(y-N*foot)))
d=ImageDraw.Draw(B)
for n,b,m,c,t,hp in F:
    x,y=G(*m); y-=1.0*CELL; w=.56*CELL; h=11*Q; d.rectangle((x-w-4*Q,y-4*Q,x+w+4*Q,y+h+4*Q),fill=(22,17,17,255)); u=2*w/5
    for i in range(5): d.rectangle((x-w+i*u+Q,y,x-w+(i+1)*u-Q,y+h),fill=(*T[t],255) if i<hp else (74,64,64,255))
B.alpha_composite(o('hud')); B.convert('RGB').save('kadr.png'); B.resize((1920,1080),Image.LANCZOS).convert('RGB').save('kadr_1080.png')
