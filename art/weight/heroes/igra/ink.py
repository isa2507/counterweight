# ink2.py : цвет большими пятнами, штрих только в тени, толстый контур
import sys,json,math,numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as G, distance_transform_edt as E
K=np.array((22,17,17.)); IV=np.array((236,226,203.))
BN=(232,222,196); DK=(76,65,59); RU=(176,108,74)
C=dict(copper=(152,88,60),brass=BN,iron=(160,149,130),mask=BN,steel=BN,lead=DK,canvas=(150,136,116),rubber=DK,glass=(24,18,18),bronze=(108,124,98),cloth=DK,boot=DK,skin=(156,115,88),dark=(20,15,15),eye=(240,226,184),trouser=DK,vest=(150,106,64),shirt=(206,194,168),glove=DK,dial=BN,wood=RU,stripe=BN,leather=(158,96,62),hood=DK,gaunt=BN,plate=BN,coat=(70,58,53),porc=(236,233,224),gold=(192,148,72),plum=(112,62,98),teal=(62,118,120),eye_=(246,238,200))
def ink(path,team,unit,heat=(20,15,15),mask=0):
    k=unit/545; line=12.6*k; ring=8*k
    c,d,i=[np.asarray(Image.open(path+k).convert('RGBA')).astype(np.float32) for k in('_c.png','_d.png','_i.png')]; N=json.load(open(path+'.json')); a=c[...,3]/255; body=(a>.5)&(i[...,3]>127)
    nr=E(~body,return_distances=False,return_indices=True); sh=(c[...,:3].mean(-1)/255/np.maximum(a,.02))[nr[0],nr[1]]; dep=(d[...,0]/255)[nr[0],nr[1]]; key=(i[...,0]*256+i[...,1]).astype(int)[nr[0],nr[1]]; mi=((i[...,2]-4)/8).round().astype(int).clip(0,len(N)-1)[nr[0],nr[1]]
    z=np.asarray(Image.open(path+'_s.png').convert('RGBA')).astype(np.float32); cast=G(sh-(z[...,:3].mean(-1)/255/np.maximum(a,.02))[nr[0],nr[1]],2.5*k)>.13
    H,W=a.shape; yy,xx=np.mgrid[0:H,0:W]; s=G(sh,6*k); rs=np.random.RandomState(4); w=G(rs.rand(H,W),14*k); w=(w-w.mean())/w.std()
    pal=np.array([team if n=='team' else heat if n=='heat' else C[n] for n in N],np.float32); rgb=pal[mi]; nm=np.array(N)[mi]
    st=nm=='stripe'; rgb=np.where((st&(((yy+xx*.12+w*3)%62)<27))[...,None],np.array((70,64,72.)),rgb)
    metal=np.isin(nm,['copper','brass','iron','steel','bronze','lead'])
    team_=nm=='team'; rgb=np.where(team_[...,None],rgb*.90,rgb); live=np.isin(nm,['eye','heat','dark']); shine=np.isin(nm,['gold','teal','copper','bronze','iron','lead'])&(s>.93)&~cast; rgb=np.where((cast&~live)[...,None],rgb*np.array((.60,.55,.56)),rgb); rgb=np.where(shine[...,None],np.minimum(255,rgb*1.20+10),rgb); out=rgb.copy(); soft=np.isin(nm,['cloth','boot','trouser','hood','lead','rubber','coat','glove'])
    ph=((xx*.42+yy*.91)+dep*520*k+w*2.0*k)/(30*k); tri=np.abs(ph%1-.5)*2; easy=np.isin(nm,['porc','eye_','team','steel','mask','dial']); lo=np.where(easy,.20,np.where(soft,.36,.36)); hi=np.where(easy,.56,np.where(soft,.84,.80)); dk=np.clip((hi-s)/(hi-lo),0,1)**.85
    keep=(nm=='eye')|(nm=='eye_')|(nm=='heat')|(nm=='dial')&(s>.35); out[(tri<dk*1.03-.02)&~keep]=K
    e=np.zeros((H,W),bool); st2=np.zeros((H,W),bool)
    for ax in(0,1): e|=key!=np.roll(key,1,ax); st2|=np.abs(dep-np.roll(dep,1,ax))>.035
    q=E(~(e&~st2)); out[q<line*.36+w*.5*k]=K; q=E(~st2); out[q<line*.50+w*.6*k]=K; out[(nm=='eye')&(q>5*k)]=np.array(C['eye'])
    inn=E(body); out[inn<line*.62]=K; o=E(~body); rim=(~body)&(o<5.6*k); out[rim]=IV*.93; al=np.where(body|rim,255.,0.)
    if mask: return Image.fromarray(np.dstack([np.full((H,W,3),255.),np.where(body&(nm=='heat')&(inn>line*.62),255.,0)]).astype('u1'))
    return Image.fromarray(np.dstack([out,al]).clip(0,255).astype('u1'))
import os,glob
FR=2.02; FB=1.30                                         # кадр бойца и кадр ядра в клетках арены
def fit(n):                                              # все ядра одного видимого размера: круг радиусом 0,365 клетки вокруг точки попадания
    from scipy.ndimage import binary_opening
    a=np.asarray(Image.open('r2/%s_i.png'%n).convert('RGBA'))[...,3]>127; c=binary_opening(a[::4,::4],np.ones((3,3)),iterations=8); y,x=np.nonzero(c); return .365/((a.sum()/np.pi)**.5),x.mean()*4+1.5,y.mean()*4+1.5
TEAM=[(74,163,255),(85,196,140),(214,210,87),(180,135,242),(228,224,216),(233,134,196),(53,198,204),(169,143,110)]
def go(p):                                               # r/3-diver_stoit_4 : цвет игрока 3; b_ - ядро
    n=os.path.basename(p)[:-6]; t,m=n.split('-'); t=TEAM[int(t)]; N=np.asarray(Image.open(p)).shape[0]
    if m[:2]!='b_': ink('r2/'+n,t,N/FR).resize((512,512),Image.LANCZOS).save(OUT+m+'.png'); return
    cell,x,y=fit(n); r=FB/2/cell
    for q,h in(('',0),('_h',1)): ink('r2/'+n,t,1/cell,mask=h).transform((384,384),Image.EXTENT,(x-r,y-r,x+r,y+r),Image.BICUBIC).save(OUT+m+q+'.png')
if __name__=='__main__':
    from multiprocessing import Pool
    OUT=sys.argv[1].rstrip('/')+'/'; os.makedirs(OUT,exist_ok=True)
    with Pool(4) as q: q.map(go,sorted(p for p in glob.glob('r2/*_c.png') if not os.path.exists(OUT+os.path.basename(p)[2:-6]+'.png')))
