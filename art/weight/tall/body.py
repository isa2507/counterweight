# Боец в полный рост под нарисованный портрет. 1 единица = 100 px экрана 1920x1080, ноль у подошв. Портрет ложится сверху: он закрывает всё выше 4.29.
# body.py выход процент [id]
from forge import *
OUT,PCT=sys.argv[1],int(sys.argv[2]); IDS=len(sys.argv)>3 and sys.argv[3]=='id'
# ---------- туловище
tube([V(0,.02,2.9),V(0,.02,3.75),V(0,0,4.4),V(0,0,5.0)],[(.80,.52),(.78,.50),(1.0,.60),(1.12,.66)],SKIN)
tube([V(0,0,3.80),V(0,-.02,4.15),V(0,-.03,4.5),V(0,0,5.0)],[(.76,.52),(.84,.60),(.94,.68),(.98,.68)],IRON,.05,keel=.10)
for k in range(2): band(4.20-k*.19,3.94-k*.19,(.83-k*.02,.58),(.87-k*.03,.62),IRON,dip=.06,keel=.08)
# юбка из лам
for k in range(3): band(3.66-k*.20,3.37-k*.20,(.80+k*.05,.55+k*.03),(.87+k*.055,.61+k*.035),IRON,dip=.05,keel=.05)
band(3.84,3.62,(.86,.61),(.87,.62),DARK,thick=.07); 
for a in range(-60,61,24):
    if abs(a)>14: q=math.radians(a); rivet(V(math.sin(q)*.91,-math.cos(q)*.665,3.72),.045,BRASS)
# пряжка: кольцо и ядро - знак игры
tor(V(0,-.74,3.71),.20,.052,BRASS); ball(V(0,-.72,3.71),.105,BRASS,(1,.7,1))
# полотнище
def flap(u,v):
    x=(u-.5)*(.56+.16*v)+.03*math.sin(v*4); z=3.48-v*1.78; y=-.72-.14*math.sin(v*2.4)+(.075*math.sin(u*13+v*1.7)+.05*math.sin(u*5+v*5))*min(1,v*1.6)
    if v>.86: z+=.10*abs(math.sin(u*17+.6))*(v-.86)/.14+.07*math.sin(u*41)*(v-.86)/.14
    return V(x,y,z)
sheet(flap,60,60,RED,.03)
def seal(u,v): a=math.tau*u; r=lerp(.125,.165,v); p=flap(.5+math.sin(a)*r/.68,(3.48-(2.52+math.cos(a)*r))/1.78); return p+V(0,-.03,0)
sheet(seal,48,3,BONE,.012,True)
def dot(u,v): a=math.tau*u; r=lerp(.001,.062,v); p=flap(.5+math.sin(a)*r/.68,(3.48-(2.52+math.cos(a)*r))/1.78); return p+V(0,-.03,0)
sheet(dot,32,4,BONE,.012,True)
# ---------- ноги
for q in(-1,1):
    hip,knee,ank=V(q*.44,.02,3.12),V(q*.62,-.10+STRIDE.get(q,0)*.62,1.92),V(q*.72,.04+STRIDE.get(q,0),.44)
    tube([hip,knee.lerp(hip,.45),knee,knee.lerp(ank,.35),ank],[(.40,.42),(.37,.40),(.27,.29),(.29,.32),(.19,.21)],SKIN)
    a=hip.lerp(knee,.10); b=hip.lerp(knee,.86); d=(b-a)                       # набедренник: три ламы
    for k in range(3):
        p0,p1=a+d*(k*.31),a+d*(k*.31+.42); tube([p0,p1],[(.415-k*.04,.43-k*.035),(.43-k*.04,.45-k*.035)],IRON,.05,keel=.06,nv=10)
    # набедренный щиток поверх, на ремнях к юбке
    def tas(u,v,q=q):
        an=math.radians((u-.5)*104+q*34); w=1-.40*max(0,v-.40)/.60; an2=math.radians(q*34)+(an-math.radians(q*34))*w
        r=.60+.05*v; c=V(q*.40,.06,0); pt=.10*(1-abs(u-.5)*2)*v
        return c+V(math.sin(an2)*r,-math.cos(an2)*r-.05*(1-abs(u-.5)*2),3.18-v*.66-pt)
    sheet(tas,40,18,IRON,.055)
    def tas2(u,v,q=q): p=tas(u,.10+v*.13); c=V(q*.40,.06,p.z); return c+(p-c)*1.055
    sheet(tas2,40,5,DARK,.03)
    for u in(.18,.82): p=tas(u,.16); rivet(p+V(0,-.07,0),.045)
    # колено
    kp=knee+V(q*.01,-.10,0)
    def pol(u,v,q=q):
        an=math.radians((u-.5)*176); z=(v-.5)*.62; r=.385*math.sqrt(max(.05,1-(abs(v-.5)*1.42)**2)); kl=.07*max(0,1-abs(u-.5)*7)
        return kp+V(math.sin(an)*r*.98,-math.cos(an)*r*.95-kl,-z)
    sheet(pol,44,22,IRON,.05)
    for s in(-1,1): tube([knee+V(0,-.02,.27*s+.02),knee+V(q*.01*s,-.03,.45*s+.02)],[(.330,.35),(.345,.37)],DARK,.045,keel=.04,nv=6)
    wing=knee+V(q*.34,-.12,0); ball(wing,.215,IRON,(.34,.95,1.10)); rivet(wing+V(q*.05,-.14,.0),.045)
    # голень
    s0,s1=knee.lerp(ank,.17),knee.lerp(ank,.97)
    tube([s0,s0.lerp(s1,.3),s0.lerp(s1,.72),s1],[(.315,.34),(.350,.375),(.262,.285),(.225,.25)],IRON,.05,keel=.10)
    tube([s0.lerp(s1,.84),s0.lerp(s1,1.02)],[(.25,.29),(.30,.35)],DARK,.05,nv=6)
    # сапог: сплошная стопа с острым носком, поверх неё ламы
    yaw=q*.30; f=Quaternion((0,0,1),yaw); g=V(ank.x,ank.y,0)
    def half(t): return (.235+.10*math.sin(min(1.0,t*1.05)*math.pi*.86))*(1-max(0,t-.70)**1.35*2.15), .46-.30*t+.05*math.sin(t*math.pi)
    def foot(u,v): 
        t=v*.80; w,h=half(t); an=math.tau*u; sx,cz=math.sin(an),-math.cos(an); return g+f@V(sx*w,.24-1.26*t,max(0,cz)*h*(.9 if cz>0 else 1)+.02)
    sheet(foot,48,30,SKIN,0,True)
    for k in range(5):
        t0,t1=.06+k*.150,.06+k*.150+.235
        def lam(u,v,t0=t0,t1=t1,e=.022+.013*(5-k)):
            t=lerp(t0,t1,v); w,h=half(min(t,.985)); an=math.radians((u-.5)*190); c=math.cos(an); return g+f@V(math.sin(an)*(w+e),.24-1.26*t-.05*max(0,c)*v,max(0,c)**.8*(h+e)+.03)
        sheet(lam,44,7,IRON,.045)
    def toe(u,v):                                  # закрытый острый носок
        t=.80+.215*math.sin(v*math.pi/2); w,h=half(min(t,.985)); k=math.cos(v*math.pi/2)**.62; an=math.radians((u-.5)*184)
        return g+f@V(math.sin(an)*(w+.055)*k,.24-1.26*t-.05,max(0,math.cos(an))**.8*(h+.050)*(.03+.97*k**.8)+.03)
    sheet(toe,44,14,DARK,.03)
    sheet(lambda u,v:g+f@V(math.sin(math.tau*u)*(half(min(.98,.5-.5*math.cos(math.tau*u)))[0]*0+.30-.02*v),.24-.70+math.cos(math.tau*u)*.76,.07*v),60,3,SKIN,.03,True)
# ---------- руки
def arm(q,sh,el,wr,fist,aim):
    tube([sh,sh.lerp(el,.5),el],[(.33,.35),(.32,.34),(.27,.29)],SKIN); tube([el,wr],[(.29,.30),(.21,.21)],SKIN)
    for k in range(2): a=sh.lerp(el,.30+k*.24); b=sh.lerp(el,.62+k*.24); tube([a,b],[(.345-k*.02,.365-k*.02),(.365-k*.02,.385-k*.02)],IRON,.045,nv=8)
    d=(wr-el).normalized(); ball(el+V(q*.01,-.05,0),.315,IRON,(1,1,.98)); ball(el+V(q*.23,-.10,0),.20,IRON,(.42,.9,1.05)); rivet(el+V(q*.24,-.29,0),.045)
    a,b=el.lerp(wr,.24),el.lerp(wr,1.0); tube([a,a.lerp(b,.4),b],[(.290,.305),(.300,.315),(.235,.245)],IRON,.05,keel=.05)
    # раструб и кулак
    c0,c1=el.lerp(wr,.62),el.lerp(wr,1.02); tube([c0,c0.lerp(c1,.5),c1],[(.385,.395),(.330,.340),(.262,.270)],IRON,.055); tube([c0.lerp(c1,.02),c0.lerp(c1,.16)],[(.415,.425),(.40,.41)],DARK,.03,nv=4)
    G=1.22; fist=wr+(fist-wr).normalized()*.34; Q=V(0,0,-1).rotation_difference((fist-wr).normalized())@Quaternion((0,0,1),aim); at=lambda x,y,z: fist+Q@V(x*G,y*G,z*G)
    o=box(fist,(.50*G,.40*G,.42*G),SKIN,bev=.12); o.rotation_mode='QUATERNION'; o.rotation_quaternion=Q
    def bk(u,v): an=math.radians((u-.5)*150); return at(math.sin(an)*(.27+.05*v),-math.cos(an)*(.225+.035*v),.36-v*.38)
    sheet(bk,30,8,IRON,.05)
    for k in range(4):
        x=(k-1.5)*.132
        for (y,z,sy,sz,rx) in((-.245,-.075,.13,.17,.25),(-.235,-.225,.13,.15,-.45)):
            o=box(at(x,y,z),(.122*G,sy*G,sz*G),IRON,bev=.035); o.rotation_mode='QUATERNION'; o.rotation_quaternion=Q@Quaternion((1,0,0),rx)
        o=ball(at(x,-.265,.02),.062*G,IRON,(1,.8,.8))
    o=box(at(-q*.18,-.30,-.16),(.30*G,.13*G,.13*G),IRON,bev=.045); o.rotation_mode='QUATERNION'; o.rotation_quaternion=Q@Quaternion((0,1,0),q*.35)
A=V(-1.36,-.42,2.62); B=V(1.00,-1.02,3.16)
arm(-1,V(-1.02,0,4.85),V(-1.24,.12,3.86),V(-1.35,-.26,3.02),V(-1.38,-.44,2.5),0.18)
arm(1,V(1.02,0,4.85),V(1.34,.10,3.92),V(1.20,-.66,3.36),V(1.00,-1.10,3.10),-0.30)
# ---------- цепь: свисает из левой, проходит через правую и уходит к ядру
R=V(1.50,-1.40,1.10) if len(sys.argv)<5 else V(*map(float,sys.argv[4].split(',')))
chain([V(-1.44,-.46,1.94),V(-1.44,-.46,2.55)],.24)
chain(sag(A+V(.08,-.12,-.14),B+V(-.16,-.10,-.12),1.05),.24); chain(sag(B+V(.12,-.08,-.18),R,.10,12),.24)
for at,sz in ((V(-1.02,-.05,4.98),(.66,.70,.62)),(V(1.02,-.05,4.98),(.66,.70,.62)),(V(0,-.12,5.5),(.8,.8,.8))):
    o=ball(at,1,DARK,sz); o.visible_camera=False; made.pop()
# ---------- свет: холодный сверху слева, горячий справа сзади
area((-6.2,-5.5,9.0),(0,0,2.6),2.0,2450,(.96,.95,1)); area((5.2,5.4,5.0),(0,0,3.2),1.5,900,(1,.27,.035)); area((4.4,5.0,.8),(0,0,1.4),1.5,420,(1,.25,.03)); area((1.5,-9,2.0),(0,0,2.6),7,55,(.9,.85,.9))
shoot(OUT,PCT,IDS,9,(0,0,(2.8-.55)/math.cos(math.radians(9))),4.6,5.6)
