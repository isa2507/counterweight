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
