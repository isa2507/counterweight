"""Звуки компьютерной версии: точный перехват, начало раунда, «рука свободна». python art/weight/sfx_pc.py -> assets/weight/{precise,round,ready}.wav"""
import numpy as np, wave
from pathlib import Path
R=44100; rng=np.random.default_rng(1701); out=Path(__file__).resolve().parents[2]/"assets/weight"
def time(s):return np.arange(round(R*s))/R
def impact(s, f, decay, partials):
 t=time(s)
 return sum(a*np.sin(2*np.pi*f*r*t+phi)*np.exp(-t*decay*k) for r,a,k,phi in partials)
def noise(s,lo,hi,decay):
 t=time(s);q=np.fft.rfft(rng.normal(0,1,len(t)));f=np.fft.rfftfreq(len(t),1/R)
 q[(f<lo)|(f>hi)]=0
 y=np.fft.irfft(q,len(t));return y/max(1e-9,np.max(np.abs(y)))*np.exp(-t*decay)
def slide(s, f0, f1, decay):
 t=time(s);freq=f1+(f0-f1)*np.exp(-24*t)
 return np.sin(2*np.pi*np.cumsum(freq)/R)*np.exp(-decay*t)
def add(s,*parts):
 y=np.zeros(len(time(s)))
 for at,x in parts:
  i=round(at*R);n=min(len(y)-i,len(x));y[i:i+n]+=x[:n]
 return y
def save(name,y,level=.80):
 y=np.tanh(y*0.8);y=y/max(1e-9,np.max(np.abs(y)))*level
 y[:44]*=np.linspace(0,1,44);y[-441:]*=np.linspace(1,0,441)
 with wave.open(str(out/(name+'.wav')),'wb') as f:f.setnchannels(1);f.setsampwidth(2);f.setframerate(R);f.writeframes(np.int16(y*32767).tobytes())
partials=[(1,1,1,0),(1.73,.50,1.4,.6),(2.62,.34,1.9,2),(3.91,.23,2.6,1.4),(5.37,.12,3.2,.4)]
save("precise",add(.66,(0,1.2*noise(.04,1800,10500,100)),(0,.9*impact(.52,594,11,partials)),(0,.8*slide(.18,210,65,24)),(.055,.55*impact(.32,974,13,partials)),(.105,.35*noise(.18,800,6400,18))))
save("round",add(.75,(0,1.5*slide(.55,134,39,5.8)),(0,.75*impact(.65,167,5.4,partials)),(0,.8*noise(.13,110,4500,27)),(.095,.42*impact(.45,338,8,partials)),(.20,.25*noise(.25,1200,4500,9))),.74)
save("ready",add(.16,(0,.9*noise(.07,1400,8000,53)),(.015,.45*impact(.13,610,43,partials))),.52)
# финал один на один: удар гонга-наковальни и пульс, который учащается
save("gong",add(2.2,(0,1.3*impact(2.1,98,1.5,partials)),(0,.9*impact(1.6,196.8,2.1,partials)),(0,1.1*slide(.7,120,34,4.6)),(0,.6*noise(.10,300,5200,34)),(.012,.30*impact(1.9,293,1.9,partials))),.80)
save("heart",add(.42,(0,1.3*slide(.20,96,40,17)),(0,.10*noise(.05,60,420,40)),(.155,.85*slide(.22,78,34,18))),.72)
# тяжёлый выдох и вдох: промахнулся смертельным
def breath(s,lo,hi,peak):
 t=time(s);q=np.fft.rfft(rng.normal(0,1,len(t)));f=np.fft.rfftfreq(len(t),1/R)
 q*=np.exp(-((np.log2(np.maximum(f,1))-np.log2((lo*hi)**.5))/(.5*np.log2(hi/lo)))**2)
 y=np.fft.irfft(q,len(t));x=t/s;return y/np.max(np.abs(y))*np.where(x<peak,x/peak,((1-x)/(1-peak)))**1.6
save("pant",add(1.05,(0,1.0*breath(.52,260,1500,.22)),(.0,.35*slide(.16,120,70,20)),(.60,.55*breath(.40,500,2600,.6))),.55)
# железный великан: шаг и удар, скрип замаха, падение; события арен: гудок, поезд, лёд, лава, тревога
def rubble(s,n,lo,hi,decay,seed):
 r=np.random.default_rng(seed);return add(s,*[(float(a),float(r.uniform(.2,1))*noise(.09,lo,hi,55)) for a in np.sort(r.exponential(s/decay,n)) if a<s-.1])
save("quake",add(1.15,(0,1.7*slide(.95,92,27,4.2)),(0,.9*noise(.22,60,900,16)),(0,.55*impact(.8,61,5,partials)),(.03,.45*rubble(1.05,26,500,3800,4,7))),.84)
def creak(s,f0,f1):
 t=time(s);x=t/s;f=f0+(f1-f0)*x+9*np.sin(2*np.pi*5.3*t);ph=2*np.pi*np.cumsum(f)/R
 y=np.sign(np.sin(ph))*.35+np.sin(ph*2.03)*.35+np.sin(ph*3.97)*.22;g=.6+.4*np.sign(np.sin(2*np.pi*np.cumsum(18+26*x)/R));return y*g*np.sin(np.pi*np.minimum(1,x*1.02))**.7
save("creak",add(1.0,(0,.55*creak(.95,74,121)),(0,.30*breath(.95,180,1900,.75)),(.80,.45*impact(.2,212,24,partials))),.60)
save("ruins",add(2.6,(0,1.6*slide(1.4,110,24,3.0)),(0,.9*noise(.5,60,1600,7)),(.0,.8*impact(1.6,87,2.6,partials)),(.22,.55*impact(1.2,139,4,partials)),(.46,.5*impact(1.0,118,5,partials)),(.80,.40*impact(.9,176,6,partials)),(.05,.6*rubble(2.4,70,400,4600,3.2,11)),(.35,.35*breath(2.1,900,5200,.18))),.84)
def whistle(s,fs):
 t=time(s);x=t/s;e=np.minimum(1,t/.07)*np.minimum(1,(s-t)/.16);v=1+.004*np.sin(2*np.pi*6.1*t)-.05*np.exp(-t*16)
 return e*sum(np.sin(2*np.pi*np.cumsum(f*v)/R)+.30*np.sin(4*np.pi*np.cumsum(f*v)/R) for f in fs)/len(fs)
save("horn",add(1.7,(0,.9*whistle(.42,(466,587,698))),(.52,1.0*whistle(1.1,(466,587,698))),(0,.18*breath(.45,1500,6500,.3)),(.52,.20*breath(1.15,1500,6500,.3))),.52)
def rumble(s):
 t=time(s);x=t/s;e=np.sin(np.pi*x)**.8;clack=[(k*.137+(.045 if k%2 else 0),(.5+.5*np.sin(np.pi*k*.137/s))*impact(.10,196 if k%2 else 170,46,partials)) for k in range(int((s-.12)/.137))]
 return .8*e*noise(s,38,420,0)+.35*e*noise(s,700,2600,0)+.55*add(s,*clack)
save("train",rumble(2.6),.80)
save("split",add(1.2,(0,1.0*noise(.05,1600,11000,90)),(0,.9*slide(.7,160,38,6)),(.05,.7*rubble(1.1,40,1800,9000,5,23)),(.01,.35*impact(.6,1240,10,partials)),(.14,.7*noise(.06,900,8000,70)),(.30,.5*breath(.8,300,2400,.12))),.72)
def bubbles(s,n,seed):
 r=np.random.default_rng(seed);out_=[]
 for a in np.sort(r.uniform(0,s-.2,n)):
  d=r.uniform(.06,.14);t=time(d);f=r.uniform(90,230);out_.append((float(a),r.uniform(.4,1)*np.sin(2*np.pi*np.cumsum(f*(1+1.6*t/d))/R)*np.sin(np.pi*t/d)))
 return add(s,*out_)
save("lava",add(1.6,(0,1.2*slide(.8,120,36,5)),(0,.7*breath(1.3,220,2600,.10)),(.05,.7*bubbles(1.5,26,5))),.74)
save("alarm",add(1.5,(0,.8*impact(.7,311,4.5,partials)),(.24,.8*impact(.7,311,4.5,partials)),(.48,1.0*impact(1.0,233,3.6,partials)),(0,.5*slide(.4,90,46,9))),.62)
# способности: ток, заряд, челюсти капкана, зеркало, рокировка, цепь
def spark(s,n,seed):
 r=np.random.default_rng(seed);return add(s,*[(float(a),float(r.uniform(.3,1))*noise(float(r.uniform(.006,.022)),1500,12000,160)) for a in np.sort(r.beta(1.1,2.6,n))*(s-.05)])
def buzz(s,f,fall):
 t=time(s);ph=2*np.pi*f*t;return (np.sign(np.sin(ph))*.5+np.sin(ph*3.01)*.3+np.sin(ph*7.03)*.2)*np.exp(-t*fall)*(.75+.25*np.sign(np.sin(2*np.pi*31*t)))
save("zap",add(.85,(0,1.2*noise(.05,900,12000,70)),(0,.9*slide(.4,240,46,9)),(0,.55*buzz(.55,98,7)),(.01,.95*spark(.8,46,31))),.76)
save("charge",add(.42,(0,.35*np.flip(buzz(.36,147,6))),(0,.7*np.flip(spark(.38,18,8))),(.33,.5*impact(.09,1180,40,partials))),.50)
save("jaw",add(.55,(0,.8*noise(.03,1200,9000,120)),(.045,1.3*noise(.06,500,7000,60)),(.045,1.0*impact(.45,318,11,partials)),(.05,.8*slide(.2,170,60,20)),(.085,.5*impact(.35,547,15,partials))),.80)
save("glass",add(1.0,(0,.5*noise(.02,3000,13000,160)),(0,.8*impact(.95,1318,5,[(1,1,1,0),(2.01,.45,1.3,1),(2.98,.35,1.7,2),(4.43,.2,2.4,.5)])),(.03,.5*impact(.8,1976,7,[(1,1,1,0),(2.4,.3,1.6,1)])),(0,.6*slide(.2,260,90,18))),.62)
def sweep(s,f0,f1):
 t=time(s);x=t/s;return np.sin(2*np.pi*np.cumsum(f0*(f1/f0)**x)/R)*np.sin(np.pi*x)**1.2
save("swap",add(.55,(0,.7*sweep(.24,180,900)),(.20,.7*sweep(.26,900,160)),(0,.5*breath(.45,500,5200,.5)),(.23,.7*noise(.04,1200,9000,90)),(.23,.6*slide(.25,160,52,13))),.70)
save("rattle",add(.75,*[(k*.052+(k%3)*.007,(1-.055*k)*add(.13,(0,.6*impact(.12,820+(k*137)%410,34,partials)),(0,.5*noise(.03,1500,8000,110)))) for k in range(12)]),.55)
# огненный шар: вспышка и гул с потрескиванием; разряд: длинная дуга по цепи с ударом в начале
def roar(s,fall,seed):
 t=time(s);r=np.random.default_rng(seed);w=np.interp(t,np.linspace(0,s,round(s*22)),r.uniform(.35,1,round(s*22)));return noise(s,90,1100,0)*w*np.exp(-t*fall)
def crackle(s,n,seed):
 r=np.random.default_rng(seed);return add(s,*[(float(a),float(r.uniform(.25,1))*noise(float(r.uniform(.004,.014)),900,7000,210)) for a in np.sort(r.uniform(0,s-.05,n))])
save("flame",add(1.0,(0,1.1*breath(.42,140,1900,.16)),(0,.8*slide(.35,150,42,9)),(.05,1.0*roar(.92,3.4,37)),(.08,.45*crackle(.88,24,41))),.74)
save("arc",add(1.15,(0,1.3*noise(.05,700,12000,60)),(0,1.1*slide(.5,310,40,8)),(0,.75*buzz(.95,98,3.6)),(.02,.5*buzz(.6,147,6)),(.01,1.0*spark(1.1,80,43)),(.02,.45*impact(.7,392,8,partials))),.80)
# низ под сильным и смертельным ударом: глухой толчок с хрустом пола
save("blow2",add(.42,(0,1.6*slide(.34,128,44,10)),(0,.55*noise(.05,120,1500,50)),(0,.40*impact(.28,98,13,partials)),(.02,.35*rubble(.36,7,500,3200,7,61))),.80)
save("blow3",add(1.05,(0,1.9*slide(.85,112,29,4.6)),(0,.9*noise(.09,70,1300,30)),(0,.60*impact(.7,61,6,partials)),(.03,.50*rubble(.95,22,380,3600,5,67)),(.05,.30*impact(.6,147,7,partials))),.90)
