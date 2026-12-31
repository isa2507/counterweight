# ink2.py : цвет большими пятнами, штрих только в тени, толстый контур
import sys,json,math,numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as G, distance_transform_edt as E
K=np.array((22,17,17.)); IV=np.array((238,228,204.))
BN=(232,222,196); DK=(88,75,67); RU=(176,108,74)
C=dict(copper=(152,88,60),brass=BN,iron=(160,149,130),mask=BN,steel=BN,lead=DK,canvas=(150,136,116),rubber=DK,glass=(24,18,18),bronze=(108,124,98),cloth=DK,boot=DK,skin=(168,124,94),dark=(20,15,15),eye=(240,226,184),trouser=DK,vest=(150,106,64),shirt=(206,194,168),glove=DK,dial=BN,wood=RU,stripe=BN,leather=(158,96,62),hood=DK,gaunt=BN,plate=BN,coat=(70,58,53))
def ink(path,team,line=12.0,ring=8.0,heat=(20,15,15)):
    c,d,i=[np.asarray(Image.open(path+k).convert('RGBA')).astype(np.float32) for k in('_c.png','_d.png','_i.png')]; N=json.load(open(path+'.json')); a=c[...,3]/255; body=(a>.5)&(i[...,3]>127)
    nr=E(~body,return_distances=False,return_indices=True); sh=(c[...,:3].mean(-1)/255/np.maximum(a,.02))[nr[0],nr[1]]; dep=(d[...,0]/255)[nr[0],nr[1]]; key=(i[...,0]*256+i[...,1]).astype(int)[nr[0],nr[1]]; mi=((i[...,2]-4)/8).round().astype(int).clip(0,len(N)-1)[nr[0],nr[1]]
    z=np.asarray(Image.open(path+'_s.png').convert('RGBA')).astype(np.float32); cast=G(sh-(z[...,:3].mean(-1)/255/np.maximum(a,.02))[nr[0],nr[1]],2.5)>.13
    H,W=a.shape; yy,xx=np.mgrid[0:H,0:W]; s=G(sh,6); rs=np.random.RandomState(4); w=G(rs.rand(H,W),14); w=(w-w.mean())/w.std()
    pal=np.array([team if n=='team' else heat if n=='heat' else C[n] for n in N],np.float32); rgb=pal[mi]; nm=np.array(N)[mi]
    st=nm=='stripe'; rgb=np.where((st&(((yy+xx*.12+w*3)%62)<27))[...,None],np.array((70,64,72.)),rgb)
    metal=np.isin(nm,['copper','brass','iron','steel','bronze','lead'])
    team_=nm=='team'; rgb=np.where(team_[...,None],rgb*.90,rgb); live=np.isin(nm,['eye','heat','dark']); shine=np.isin(nm,['copper','bronze','iron','lead'])&(s>.93)&~cast; rgb=np.where((cast&~live)[...,None],rgb*np.array((.60,.55,.56)),rgb); rgb=np.where(shine[...,None],np.minimum(255,rgb*1.20+10),rgb); out=rgb.copy(); soft=np.isin(nm,['cloth','boot','trouser','hood','lead','rubber','coat','glove'])
    ph=((xx*.10+yy*.99)+dep*520+w*2.0)/30; tri=np.abs(ph%1-.5)*2; easy=np.isin(nm,['team','steel','mask','dial']); lo=np.where(easy,.20,np.where(soft,.36,.36)); hi=np.where(easy,.56,np.where(soft,.84,.80)); dk=np.clip((hi-s)/(hi-lo),0,1)**.85
    keep=(nm=='eye')|(nm=='heat')|(nm=='dial')&(s>.35); out[(tri<dk*1.03-.02)&~keep]=K
    e=np.zeros((H,W),bool); st2=np.zeros((H,W),bool)
    for ax in(0,1): e|=key!=np.roll(key,1,ax); st2|=np.abs(dep-np.roll(dep,1,ax))>.035
    q=E(~(e&~st2)); out[q<line*.36+w*.5]=K; q=E(~st2); out[q<line*.50+w*.6]=K; out[(nm=='eye')&(q>5)]=np.array(C['eye'])
    inn=E(body); out[inn<line*.75]=K; o=E(~body); al=np.where(o<ring*.55+.0,1.,0.); out[~body]=K; al2=(o>=ring*.55)&(o<ring*1.05); out[al2]=IV; al[al2]=1; out[al2]=np.array((150,118,96.))
    return Image.fromarray(np.dstack([out,al*255]).clip(0,255).astype('u1'))
