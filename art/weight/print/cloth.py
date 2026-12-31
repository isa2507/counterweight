# Узоры накидок: x, y - доли полотна (0..1), k - высота к ширине. Одни и те же для афиши и для боя. Правда - вторая краска.
import numpy as np
NAMES=['Гладкая','Полосы','Шашки','Молнии','Заклёпки','Чешуя','Крест','Зубья']
def pattern(n,x,y,k=2.9):
    f=lambda v:np.floor(v).astype(int); Y=y*k                       # Y в долях ширины
    if n==1: return (Y%.44)<.20
    if n==2: return (f(x*3)+f(Y*3))%2==0
    if n==3: t=np.abs(((x*2)%1)-.5)*2; return ((Y+t*.24)%.40)<.15
    if n==4: r=.105; v=.36; o=(f(Y/v)%2)*.5; return np.hypot((((x*2.6+o)%1)-.5)/2.6,(Y%v)-v/2)<r
    if n==5:
        out=np.zeros(np.shape(x),bool); s=1/2.5; row=f(Y/(s*.5))
        o=(row%2)*.5*s; cx=(f((x-o)/s)+.5)*s+o; cy=row*s*.5; d=np.hypot(x-cx,Y-cy); return (d>s*.36)&(d<s*.50)
    if n==6: return (np.abs(x-.5)<.13)|(np.abs(Y-1.02)<.13)
    if n==7: t=np.abs(((Y/.34)%1)-.5)*2; return (x<.34*t)|(x>1-.34*t)
    return np.zeros(np.shape(x),bool)
