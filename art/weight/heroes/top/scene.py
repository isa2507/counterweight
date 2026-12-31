import json,math; from PIL import Image,ImageDraw,ImageFont
S='../st/'; Q=2; o=lambda n:Image.open(S+'n80_%s.png'%n).convert('RGBA').resize((1920*Q,1080*Q),Image.LANCZOS)
B=o('floor'); B.alpha_composite(o('blocks')); CELL=114.56*Q
G=lambda x,y:((x-17.003)*CELL,(y-8.999)*CELL)
T=[(74,163,255),(214,210,87),(85,196,140),(180,135,242),(228,224,216),(233,134,196)]
import sys; H=float(sys.argv[1]) if len(sys.argv)>1 else 1.56          # рост в клетках вместе с шапкой
F=[('diver','b_mine',(24.55,14.0),(26.35,13.9),0,4),('ringer','b_bell',(28.4,12.3),(27.65,13.75),1,4),('clock','b_clock',(19.3,11.9),(20.7,12.85),2,3),('saw','b_saw',(32.0,15.5),(30.35,15.0),3,2),('convict','b_convict',(18.9,17.3),(20.6,17.2),4,5)]
F=[f for f in F]
import numpy as np
def sh(x,y,rx,ry):
    X0,Y0,WX,HY=int(x-rx*1.2),int(y-ry*1.6),int(rx*4),int(ry*3.2); yy,xx=np.mgrid[0:HY,0:WX].astype(float); xx+=X0-x; yy+=Y0-y; m=((xx/rx)**2+(yy/ry)**2)<1; far=(xx-rx*.75)/(rx*1.25); m2=(((xx-rx*.75)/(rx*1.15))**2+(yy/(ry*.92))**2<1)&(np.abs(((yy+xx*.12)/(6.2*Q))%1-.5)*2>far.clip(0,1)*1.05)
    L=Image.fromarray(np.dstack([np.full(m.shape,20.),np.full(m.shape,11.),np.full(m.shape,12.),(m|m2)*150.]).astype('u1')); B.alpha_composite(L.crop((max(0,-X0),0,WX,HY)),(max(0,X0),max(0,Y0)))
d=ImageDraw.Draw(B)
for n,b,m,c,t,hp in F:
    x,y=G(*m); sh(x+.10*CELL,y+.10*CELL,.46*CELL,.40*CELL); L=Image.new('RGBA',B.size); q=ImageDraw.Draw(L); r=.70*CELL; q.ellipse((x-r,y-r,x+r,y+r),outline=(22,17,17,255),width=6*Q); q.ellipse((x-r+2*Q,y-r+2*Q,x+r-2*Q,y+r-2*Q),outline=(*T[t],255),width=2*Q+1); B.alpha_composite(L)
# всё стоячее по порядку сверху вниз
J=[]
for f in F: J+= [(f[2][1],'m',f),(f[3][1]+.1,'b',f)]
for y_,k,(n,b,m,c,t,hp) in sorted(J,key=lambda a:a[1]):
    if k=='b':
        x,y=G(*c); sh(x+.10*CELL,y+.10*CELL,.32*CELL,.28*CELL); mx,my=G(*m); L_=math.hypot(x-mx,y-my); ux,uy=(x-mx)/L_,(y-my)/L_; ax,ay=mx+ux*.62*CELL,my+uy*.62*CELL; bx,by=x-ux*.34*CELL,y-uy*.34*CELL; N=6; d=ImageDraw.Draw(B)
        for i in range(N):
            u=(i+.5)/N; px,py=ax+(bx-ax)*u,ay+(by-ay)*u+math.sin(u*math.pi)*.06*CELL; r=(9 if i%2 else 7)*Q; w=(5 if i%2 else 9)*Q; d.ellipse((px-r-2*Q,py-w*.8-2*Q,px+r+2*Q,py+w*.8+2*Q),fill=(22,17,17,255)); d.ellipse((px-r,py-w*.8,px+r,py+w*.8),fill=(150,146,146,255)); d.ellipse((px-r*.45,py-w*.3,px+r*.45,py+w*.3),fill=(22,17,17,255))
        im=Image.open('r/%s.png'%b); im=im.resize((round(2.15*CELL),)*2,Image.LANCZOS); N=im.size[0]; B.alpha_composite(im,(round(x-N/2),round(y-N*(.5+(1.55-.85)*math.cos(math.radians(74))/4.4))))
    else:
        x,y=G(*m); im=Image.open('r/%s.png'%n); im=im.resize((round(2.4*CELL),)*2,Image.LANCZOS); N=im.size[0]; foot=.5; B.alpha_composite(im,(round(x-N/2),round(y-N*foot)))
d=ImageDraw.Draw(B)
for n,b,m,c,t,hp in F:
    x,y=G(*m); y-=1.0*CELL; w=.56*CELL; h=11*Q; d.rectangle((x-w-4*Q,y-4*Q,x+w+4*Q,y+h+4*Q),fill=(22,17,17,255)); u=2*w/5
    for i in range(5): d.rectangle((x-w+i*u+Q,y,x-w+(i+1)*u-Q,y+h),fill=(*T[t],255) if i<hp else (74,64,64,255))
B.alpha_composite(o('hud')); B.convert('RGB').save('kadr.png'); B.resize((1920,1080),Image.LANCZOS).convert('RGB').save('kadr_1080.png')
