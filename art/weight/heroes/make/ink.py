# ink2.py : цвет большими пятнами, штрих только в тени, толстый контур
import sys,json,math,numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as G, distance_transform_edt as E
K=np.array((22,17,17.)); IV=np.array((236,226,203.))
BN=(232,222,196); DK=(76,65,59); RU=(176,108,74)
C=dict(copper=(152,88,60),brass=BN,iron=(160,149,130),mask=BN,steel=BN,lead=DK,canvas=(150,136,116),rubber=DK,glass=(24,18,18),bronze=(108,124,98),cloth=DK,boot=DK,skin=(156,115,88),dark=(20,15,15),eye=(240,226,184),trouser=DK,vest=(150,106,64),shirt=(206,194,168),glove=DK,dial=BN,wood=RU,stripe=BN,leather=(158,96,62),hood=DK,gaunt=BN,plate=BN,coat=(70,58,53),porc=(236,233,224),gold=(192,148,72),plum=(112,62,98),teal=(62,118,120),eye_=(246,238,200),glow=(250,126,38))
def ink(path,team,unit,heat=(20,15,15),mask=0):
    k=unit/545; line=12.6*k; ring=8*k
    c,d,i=[np.asarray(Image.open(path+k).convert('RGBA')).astype(np.float32) for k in('_c.png','_d.png','_i.png')]; N=json.load(open(path+'.json')); a=c[...,3]/255; body=(a>.5)&(i[...,3]>127)
    nr=E(~body,return_distances=False,return_indices=True); sh=(c[...,:3].mean(-1)/255/np.maximum(a,.02))[nr[0],nr[1]]; dep=(d[...,0]/255)[nr[0],nr[1]]; key=(i[...,0]*256+i[...,1]).astype(int)[nr[0],nr[1]]; mi=((i[...,2]-4)/8).round().astype(int).clip(0,len(N)-1)[nr[0],nr[1]]
    z=np.asarray(Image.open(path+'_s.png').convert('RGBA')).astype(np.float32); cast=G(sh-(z[...,:3].mean(-1)/255/np.maximum(a,.02))[nr[0],nr[1]],2.5*k)>.13
    H,W=a.shape; yy,xx=np.mgrid[0:H,0:W]; s=G(sh,6*k); rs=np.random.RandomState(4); w=G(rs.rand(H,W),14*k); w=(w-w.mean())/w.std()
    pal=np.array([team if n=='team' else heat if n=='heat' else C[n] for n in N],np.float32); rgb=pal[mi]; nm=np.array(N)[mi]
    st=nm=='stripe'; rgb=np.where((st&(((yy+xx*.12+w*3)%62)<27))[...,None],np.array((70,64,72.)),rgb)
    metal=np.isin(nm,['copper','brass','iron','steel','bronze','lead'])
    team_=nm=='team'; rgb=np.where(team_[...,None],rgb*.90,rgb); live=np.isin(nm,['eye','heat','dark','glow']); shine=np.isin(nm,['gold','teal','copper','bronze','iron','lead'])&(s>.93)&~cast; rgb=np.where((cast&~live)[...,None],rgb*np.array((.60,.55,.56)),rgb); rgb=np.where(shine[...,None],np.minimum(255,rgb*1.20+10),rgb); out=rgb.copy(); soft=np.isin(nm,['cloth','boot','trouser','hood','lead','rubber','coat','glove'])
    ph=((xx*.42+yy*.91)+dep*520*k+w*2.0*k)/(30*k); tri=np.abs(ph%1-.5)*2; easy=np.isin(nm,['porc','eye_','team','steel','mask','dial']); lo=np.where(easy,.20,np.where(soft,.36,.36)); hi=np.where(easy,.56,np.where(soft,.84,.80)); dk=np.clip((hi-s)/(hi-lo),0,1)**.85
    keep=(nm=='eye')|(nm=='eye_')|(nm=='heat')|(nm=='glow')|(nm=='dial')&(s>.35); out[(tri<dk*1.03-.02)&~keep]=K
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
PX=288                                                   # кадр бойца 2.02 клетки в точках листа
def split(n,unit,box=None,size=PX):                     # рисунок без цвета игрока и отдельно цвет игрока: яркость и покрытие
    im=np.asarray(ink('r2/'+n,(255,255,255),unit)).astype(np.float32); N=json.load(open('r2/'+n+'.json')); i=np.asarray(Image.open('r2/'+n+'_i.png').convert('RGBA')).astype(np.float32); mi=((i[...,2]-4)/8).round().astype(int).clip(0,len(N)-1); m=(np.array(N)[mi]=='team')&(i[...,3]>127)&(np.abs(im[...,:3]-K).max(-1)>6)&(im[...,3]>0)
    base=im.copy(); base[m,:3]=K; v=im[...,:3].mean(-1); f=lambda q:q.resize((size,size),Image.LANCZOS) if box is None else q.transform((size*2,size*2),Image.EXTENT,box,Image.BICUBIC).resize((size,size),Image.LANCZOS)
    base[...,:3]*=base[...,3:]/255; q=np.asarray(f(Image.fromarray(base.clip(0,255).astype('u1')))).astype(np.float32); q[...,:3]=np.where(q[...,3:]>0,q[...,:3]*255/np.maximum(q[...,3:],1),22)
    t=np.asarray(f(Image.fromarray(np.dstack([np.where(m,v,0),np.where(m,255,0)]).astype('u1'),'LA'))).astype(np.float32); t[...,0]=np.where(t[...,1]>0,t[...,0]*255/np.maximum(t[...,1],1),0)
    return Image.fromarray(q.clip(0,255).astype('u1')),Image.fromarray(t.clip(0,255).astype('u1'),'LA')
def go(p):                                               # r2/diver_stoit_4 ; r2/b_mine_4 - ядро
    n=os.path.basename(p)[:-6]; N=np.asarray(Image.open(p)).shape[0]
    if n[:2]!='b_': b,t=split(n,N/FR); b.save(OUT+n+'.png'); t.save(OUT+n+'_t.png')
    else:
        cell,x,y=fit(n); r=FB/2/cell; bx=(x-r,y-r,x+r,y+r); z=round(PX*FB/FR*1.2/2)*2
        b,t=split(n,1/cell,bx,z); b.save(OUT+n+'.png'); t.save(OUT+n+'_t.png')
        h=ink('r2/'+n,(255,255,255),1/cell,mask=1).transform((z*2,z*2),Image.EXTENT,bx,Image.BICUBIC).resize((z,z),Image.LANCZOS); h.convert('LA').save(OUT+n+'_h.png')
    for q in('_c.png','_d.png','_i.png','_s.png','.json'): os.remove('r2/'+n+q)
if __name__=='__main__':
    OUT=sys.argv[1].rstrip('/')+'/'; os.makedirs(OUT,exist_ok=True)
    for p in sys.argv[2:]: go(p)
