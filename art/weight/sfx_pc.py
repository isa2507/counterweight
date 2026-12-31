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
