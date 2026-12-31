# fit.py : все ядра одного видимого размера, как сейчас в игре: площадь круга радиусом 0,365 клетки, середина в точке попадания
import numpy as np; from PIL import Image; from functools import lru_cache
from scipy.ndimage import binary_opening
@lru_cache(None)
def ball(b,want=.365):
    a=np.asarray(Image.open('r/%s_i.png'%b).convert('RGBA'))[...,3]>127; c=binary_opening(a[::4,::4],np.ones((3,3)),iterations=10); yy,xx=np.nonzero(c); n=a.shape[0]
    return want/((a.sum()/np.pi)**.5/n),(xx.mean()*4+1.5)/n,(yy.mean()*4+1.5)/n        # размер листа в клетках, середина в долях листа
