# draw.py : персонажи рисунком, без модели. Каждая часть - контур, цвет, доля тени справа; тень режется клиньями, как на гравюре
import math,sys,numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import distance_transform_edt as E
N=1000; K=np.array((20,15,15.)); BONE=(226,216,190); IRON=(156,146,128); COAT=(78,65,59); COP=(156,90,60); BRZ=(106,122,96); LEA=(140,84,56); WOOD=(162,100,68); DARK=(20,15,15)
class Pic:
    def __init__(s): s.rgb=np.zeros((N,N,3)); s.a=np.zeros((N,N)); s.rs=np.random.RandomState(3)
    def mask(s,p,smooth=True):
        P=np.array(p,float)*5
        if smooth:
            n=len(P); out=[]
            for i in range(n):
                a,b,c,d=P[i-1],P[i],P[(i+1)%n],P[(i+2)%n]
                if np.hypot(*(c-b))<2: continue
                for t in np.linspace(0,1,10,endpoint=False): out.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
            P=np.array(out)
        im=Image.new('L',(N*2,N*2)); ImageDraw.Draw(im).polygon([tuple(q*2) for q in P],fill=255); return np.asarray(im.resize((N,N),Image.BOX))>127
    def put(s,m,col,sh=.30,step=15,sp=.24,line=6.5,lit=False):
        o=E(~m)<=line; s.rgb[o]=K; s.a[o]=1; ys=np.where(m.any(1))[0]
        if not len(ys): return m
        c=np.array(col,float); s.rgb[m]=c; X=np.arange(N)
        ph=s.rs.rand()
        for y in ys:
            xs=np.where(m[y])[0]; l,r=xs[0],xs[-1]; w=max(1,r-l); k=(y/step+ph)%1; tri=1-abs(k*2-1); j=int(y/step+ph); jit=.65+.6*((j*7919)%13)/13
            f=sh*.86+sp*jit*tri**1.7
            if sh>0: q=m[y]&(X>r-w*f); s.rgb[y,q]=K
        return m
    def part(s,p,col,sh=.30,smooth=True,**k): return s.put(s.mask(p,smooth),col,sh,**k)
    def disc(s,x,y,rx,ry,col,sh=.3,**k):
        yy,xx=np.mgrid[0:N,0:N]; return s.put(((xx-x*5)/(rx*5))**2+((yy-y*5)/(ry*5))**2<1,col,sh,**k)
    def cut(s,p,w=1.1,col=K):                         # резаная линия с острыми концами
        P=np.array(p,float)*5; im=Image.new('L',(N,N)); d=ImageDraw.Draw(im); n=60; L=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]
        for t in np.linspace(0,1,n*2): x=np.interp(t*L[-1],L,P[:,0]); y=np.interp(t*L[-1],L,P[:,1]); r=w*2.6*math.sin(math.pi*min(1,max(0,.08+t*.84)))+.6; d.ellipse((x-r,y-r,x+r,y+r),fill=255)
        m=(np.asarray(im)>127)&(s.a>0); s.rgb[m]=np.array(col,float)
    def dot(s,x,y,r=1.5,col=K): yy,xx=np.mgrid[0:N,0:N]; m=((xx-x*5)**2+(yy-y*5)**2<(r*5)**2); s.rgb[m]=np.array(col,float); s.a[m]=1
    def save(s,f):
        o=(s.a==0)&(E(s.a==0)<4); s.rgb[o]=(150,118,96); a=s.a.copy(); a[o]=1; Image.fromarray(np.dstack([s.rgb,a*255]).astype('u1')).save(f)
mir=lambda p:[(200-x,y) for x,y in p]
def back(P,rag=0):
    P.part([(66,84),(48,112),(40,150),(34,172),(44,166),(48,180),(56,170),(66,182),(74,172),(100,176),(126,172),(134,184),(142,170),(153,179),(155,164),(166,170),(160,148),(152,112),(134,84)],(52,43,40),.42,smooth=False,step=22)
def legs(P,col=COAT,boot=BONE):
    for q,p in((0,[(74,132),(98,132),(97,152),(92,170),(70,170),(70,150)]),(1,[(102,132),(126,132),(131,150),(130,170),(108,170),(104,152)])): P.part(p,col,.45)
    P.part([(69,158),(93,158),(92,172),(95,184),(90,188),(60,188),(57,182),(66,174)],boot,.40); P.part([(107,158),(131,158),(134,174),(143,182),(140,188),(110,188),(106,182)],boot,.55)
    P.cut([(67,174),(80,177),(93,174)]); P.cut([(106,174),(120,177),(135,174)])
def torso(P,col): P.part([(66,82),(134,82),(140,98),(130,118),(127,138),(100,143),(73,138),(70,118),(60,98)],col,.36); P.part([(71,128),(129,128),(130,136),(100,141),(70,136)],LEA,.35)
def cloth(P,team,top=132):
    t=[c*.80 for c in team]; P.part([(87,top),(113,top),(116,164),(110,158),(105,170),(99,160),(93,168),(88,158),(83,164)],t,.16,smooth=False,sp=.34)
def arm(P,q,sl,g=BONE,up=0):                          # q=0 левая на экране, согнута; q=1 правая, держит цепь
    if q==0:
        P.part([(66,84),(48,88),(38,108),(34,124),(50,130),(60,116),(70,100)],sl,.40); P.part([(33,118),(53,124),(51,142),(33,142)],g,.36); P.cut([(33,130),(42,133),(52,131)])
        f=[(32,140),(52,140),(54,150),(50,160),(36,161),(29,152)]; P.part(f,g,.22)
        for x in(36,41.5,47): P.cut([(x,148),(x-.5,160)],1.0)
        P.cut([(48,142),(54,148),(51,154)],1.0)
    else:
        P.part([(134,84),(152,88),(162,106),(167,120),(152,128),(142,116),(130,100)],sl,.55); P.part([(149,121),(168,115),(172,133),(155,139)],g,.45); P.cut([(152,129),(162,128),(170,124)])
        P.part([(154,137),(172,131),(179,140),(177,152),(164,157),(154,150)],g,.35)
        for x in(161,166.5,172): P.cut([(x,142),(x+2,153)],1.0)
def pads(P,col=BONE):
    for q in(0,1):
        p=[(42,96),(46,80),(60,72),(76,76),(76,92),(60,98)]; p=p if q==0 else mir(p); P.part(p,col,.26 if q==0 else .58); l=[(46,88),(60,84),(75,88)]; P.cut(l if q==0 else mir(l)); P.dot(54 if q==0 else 146,79,1.4)
def body(P,team,suit,sleeve,legc=COAT,pad=True): back(P); legs(P,legc); torso(P,suit); cloth(P,team); arm(P,0,sleeve); arm(P,1,sleeve); pad and pads(P)
def eyes(P,y,x=11,c=(238,224,180)):
    for q in(-1,1): P.part([(100+q*x-6,y-1.6),(100+q*x+6,y+(-.6 if q<0 else -2.2)),(100+q*x+5,y+1.6),(100+q*x-5,y+1.6)],c,0,smooth=False,line=0)
def ringer(P,t):
    back(P); P.part([(60,186),(62,178),(90,180),(92,188)],BONE,.3); P.part([(110,188),(110,180),(136,178),(140,187)],BONE,.5)
    P.part([(68,82),(132,82),(138,120),(146,176),(136,183),(126,177),(113,184),(100,178),(88,184),(76,177),(64,183),(54,176),(62,120)],COAT,.40,smooth=False,step=20); cloth(P,t,100); P.cut([(74,104),(70,140),(66,172)]); 
    arm(P,0,COAT); arm(P,1,COAT); pads(P)
    P.part([(94,22),(94,10),(100,5),(106,10),(106,22)],IRON,.3); P.dot(100,13,2.6)
    P.part([(57,78),(63,64),(66,44),(74,28),(90,20),(110,20),(126,28),(134,44),(137,64),(143,78)],BRZ,.30,step=17); P.part([(40,92),(48,80),(60,74),(140,74),(152,80),(160,92),(150,97),(100,100),(50,97)],BONE,.30)
    P.cut([(68,38),(85,41),(115,41),(132,38)],1.2); P.cut([(67,43),(85,46),(115,46),(133,43)],.9)
    P.part([(68,54),(132,54),(130,67),(70,67)],DARK,0,line=3); eyes(P,61,14); P.cut([(80,94),(84,84),(79,76),(86,68)],1.0)
def helmet(P): P.part([(100,16),(122,20),(137,35),(142,54),(136,72),(122,82),(78,82),(64,72),(58,54),(63,35),(78,20)],COP,.28,step=17)
def port(P,x,y,r,k=1,bars=False):
    P.disc(x,y,r*k,r,BONE,.25); P.disc(x,y,r*.70*k,r*.70,DARK,0,line=0)
    for i in range(8): a=i*math.pi/4+.39; P.dot(x+math.cos(a)*r*.85*k,y+math.sin(a)*r*.85,.9)
    if bars:
        for l in([(x-r*.7,y),(x+r*.7,y)],[(x,y-r*.7),(x,y+r*.7)]): P.cut(l,1.3,BONE)
def diver(P,t):
    body(P,t,(122,110,92),(122,110,92),COAT,False); P.part([(52,96),(56,82),(74,74),(126,74),(144,82),(148,96),(132,106),(100,110),(68,106)],COP,.34); 
    for x,y in((62,92),(80,99),(100,102),(120,99),(138,92)): P.dot(x,y,1.7,BONE)
    helmet(P); P.part([(66,72),(134,72),(138,80),(100,87),(62,80)],BONE,.32); port(P,100,50,18,1,True); port(P,62.5,49,11,.55); port(P,137.5,49,11,.55); port(P,100,22,7,1.5)
    P.cut([(74,30),(70,40)],1.0,(206,140,104))
def diverB(P,t):
    back(P); legs(P); arm(P,0,(122,110,92)); arm(P,1,(122,110,92)); P.part([(52,96),(56,82),(74,74),(126,74),(144,82),(148,96),(132,106),(68,106)],COP,.34); helmet(P); port(P,100,22,7,1.5)
    for x in(83,117): P.part([(x-14,84),(x-10,74),(x+10,74),(x+14,84),(x+14,136),(x+8,146),(x-8,146),(x-14,136)],BONE,.36); P.cut([(x-14,94),(x,97),(x+14,94)],1.4); P.cut([(x-14,126),(x,129),(x+14,126)],1.4); P.part([(x-4,76),(x-5,56),(x,50),(x+5,56),(x+4,76)],DARK,0,line=2)
    P.part([(72,104),(128,104),(128,114),(72,114)],[c*.8 for c in t],.2,smooth=False)
def clock(P,t):
    body(P,t,LEA,BONE,COAT); P.part([(76,74),(124,74),(132,86),(100,96),(68,86)],[c*.8 for c in t],.3)
    for i in range(12):
        a=i*math.pi/6; c,s=math.cos(a),math.sin(a); P.part([(100+c*36-s*6,48+s*36+c*6),(100+c*45-s*5,48+s*45+c*5),(100+c*45+s*5,48+s*45-c*5),(100+c*36+s*6,48+s*36-c*6)],IRON,.35,smooth=False)
    P.disc(100,48,38,38,COP,.20); P.disc(100,48,30,30,BONE,.10,sp=.16,line=4)
    for i in range(12): a=i*math.pi/6; r0=21 if i%3==0 else 24; P.cut([(100+math.cos(a)*r0,48+math.sin(a)*r0),(100+math.cos(a)*28,48+math.sin(a)*28)],1.5 if i%3==0 else .9)
    P.cut([(100,48),(87,39)],2.0); P.cut([(100,48),(113,32)],1.5); P.dot(100,48,3.2); P.cut([(118,72),(111,62),(114,54),(105,50)],.8); P.cut([(111,62),(104,64)],.6)
def saw(P,t):
    body(P,t,LEA,(150,112,86),COAT,False)
    for x,sh in((54,.18),(146,.5)):
        pts=[]
        for i in range(12): a=i*math.pi/6; pts+= [(x+math.cos(a)*19,84+math.sin(a)*19),(x+math.cos(a+.42)*26,84+math.sin(a+.42)*26)]
        P.part(pts,BONE,sh,smooth=False); P.disc(x,84,7,7,IRON,.3,line=4); P.dot(x,84,2)
    P.part([(96,30),(92,4),(98,10),(100,0),(104,10),(109,3),(106,30)],BONE,.4,smooth=False)
    P.part([(100,14),(120,19),(131,34),(133,56),(126,78),(100,90),(74,78),(67,56),(69,34),(80,19)],COAT,.35); P.part([(66,40),(100,46),(134,40),(132,66),(122,86),(100,95),(78,86),(68,66)],BONE,.30,step=17)
    P.part([(72,53),(100,57),(128,53),(126,65),(100,69),(74,65)],DARK,0,line=3); eyes(P,61,13)
    for x in(88,100,112): P.cut([(x,76),(x,86)],1.4)
def convict(P,t):
    back(P); legs(P); torso(P,BONE)
    for y in(100,108,116,124): P.cut([(66,y),(100,y+4),(134,y)],1.9)
    cloth(P,t); arm(P,0,(150,112,86)); arm(P,1,(150,112,86)); P.part([(28,78),(172,78),(174,98),(26,98)],WOOD,.24,smooth=False); 
    for y in(84,91): P.cut([(30,y),(80,y+1),(168,y-1)],.8)
    for x in(38,162): P.part([(x-6,75),(x+6,75),(x+6,101),(x-6,101)],IRON,.35,smooth=False)
    P.part([(74,20),(126,20),(136,32),(136,84),(100,92),(64,84),(64,32)],IRON,.30,smooth=False,step=17); P.part([(63,34),(137,34),(137,43),(63,43)],BONE,.3,smooth=False); 
    P.part([(70,51),(130,51),(128,64),(72,64)],DARK,0,line=3,smooth=False); eyes(P,58,14); P.cut([(100,51),(100,64)],2.4,IRON)
    for x in(86,93,100,107,114): P.cut([(x,72),(x,82)],1.3)
    for x in(70,85,100,115,130): P.dot(x,38.5,1.4)
def ball(P,kind):
    c=(100,118)
    if kind=='b_mine':
        for i in range(8): a=i*math.pi/4+.2; x,y=c[0]+math.cos(a)*50,c[1]+math.sin(a)*50; s,q=math.sin(a),math.cos(a); P.part([(x-q*8-s*5,y-s*8+q*5),(x+q*10-s*4,y+s*10+q*4),(x+q*10+s*4,y+s*10-q*4),(x-q*8+s*5,y-s*8-q*5)],BONE,.3,smooth=False); P.disc(x+q*10,y+s*10,5,5,COP,.2,line=5)
    if kind=='b_saw':
        p=[]
        for i in range(14): a=i*math.tau/14; p+=[(c[0]+math.cos(a)*46,c[1]+math.sin(a)*46),(c[0]+math.cos(a+.36)*60,c[1]+math.sin(a+.36)*60)]
        P.part(p,BONE,.35,smooth=False)
    if kind in('b_bell','b_convict'): P.disc(100,66,9,10,IRON,.3); P.disc(100,65,4,5,(94,60,52),0,line=3)
    P.disc(*c,46,46,dict(b_mine=IRON,b_bell=BRZ,b_clock=BONE,b_convict=IRON,b_saw=BONE)[kind],.26,step=17)
    if kind=='b_mine': P.disc(88,106,6,6,COP,.2,line=5); P.disc(112,126,6,6,COP,.3,line=5)
    if kind=='b_bell': P.part([(55,120),(100,130),(145,120),(143,132),(100,143),(57,132)],BONE,.32)
    if kind=='b_clock':
        P.disc(100,116,33,33,COP,.2); P.disc(100,116,26,26,BONE,.1,sp=.16,line=4)
        for i in range(12): a=i*math.pi/6; P.cut([(100+math.cos(a)*20,116+math.sin(a)*20),(100+math.cos(a)*24,116+math.sin(a)*24)],1.2)
        P.cut([(100,116),(100,99)],2); P.cut([(100,116),(111,121)],1.8)
    if kind=='b_convict': P.part([(90,104),(110,104),(110,132),(90,132)],BONE,.25,smooth=False,line=4); P.cut([(95,110),(105,110),(98,127)],1.8)
    if kind=='b_saw': P.disc(100,118,14,14,IRON,.3,line=4); P.dot(100,118,4)
T=dict(diver=(74,163,255),ringer=(214,210,87),clock=(85,196,140),convict=(228,224,216),saw=(180,135,242),diverB=(233,134,196))
def one(n):
    P=Pic(); ball(P,n) if n.startswith('b_') else globals()[n](P,T[n]); P.save('r/%s.png'%n)
if __name__=='__main__':
    from multiprocessing import Pool
    with Pool(4) as p: p.map(one,list(T)+['b_mine','b_bell','b_clock','b_convict','b_saw'])
