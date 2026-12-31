# ink2.py : цвет большими пятнами, штрих только в тени, толстый контур
import sys,json,math,numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as G, distance_transform_edt as E
K=np.array((22,17,17.)); IV=np.array((238,228,204.))
BN=(226,217,192); RU=(170,112,86); DK=(62,48,46)
C=dict(copper=(182,108,72),brass=BN,iron=(140,132,122),mask=(186,156,96),steel=BN,lead=DK,canvas=(150,136,116),rubber=DK,glass=(28,22,22),bronze=(128,148,118),cloth=DK,boot=DK,skin=(188,140,108),dark=(22,17,17),eye=(246,232,190),trouser=DK,vest=(150,116,66),shirt=BN,glove=(112,70,56),dial=BN,wood=RU,stripe=BN,leather=(112,70,56),hood=DK)
def ink(path,team,line=10.0,ring=8.0):
    c,d,i=[np.asarray(Image.open(path+k).convert('RGBA')).astype(np.float32) for k in('_c.png','_d.png','_i.png')]; N=json.load(open(path+'.json')); a=c[...,3]/255; body=(a>.5)&(i[...,3]>127)
    nr=E(~body,return_distances=False,return_indices=True); sh=(c[...,:3].mean(-1)/255/np.maximum(a,.02))[nr[0],nr[1]]; dep=(d[...,0]/255)[nr[0],nr[1]]; key=(i[...,0]*256+i[...,1]).astype(int)[nr[0],nr[1]]; mi=((i[...,2]-4)/8).round().astype(int).clip(0,len(N)-1)[nr[0],nr[1]]
    H,W=a.shape; yy,xx=np.mgrid[0:H,0:W]; s=G(sh,5); rs=np.random.RandomState(4); w=G(rs.rand(H,W),14); w=(w-w.mean())/w.std()
    pal=np.array([team if n=='team' else C[n] for n in N],np.float32); rgb=pal[mi]; nm=np.array(N)[mi]
    st=nm=='stripe'; rgb=np.where((st&(((yy+xx*.12+w*3)%62)<27))[...,None],np.array((70,64,72.)),rgb)
    metal=np.isin(nm,['copper','brass','iron','steel','bronze','lead'])
    t=np.where(s>.55,1.0,.80)[...,None]; out=rgb*t+(1-t)*np.array((40,22,40.))*.55
    hi=metal&(s>9); out[hi]=out[hi]*.42+IV*.58
    ph=((xx*.5+yy*.87)+dep*420+w*2.2)/27; tri=np.abs(ph%1-.5)*2; dk=np.clip((.96-s)/.62,0,1); dk=np.where(np.isin(nm,['cloth','boot','trouser','hood','lead','rubber','vest','leather','glove']),np.clip((.62-s)/.60,0,.62),dk); dk=np.where(nm=='team',np.clip((.72-s)/.75,0,.65),dk)
    out[(tri<dk*1.02)&(nm!='eye')&(nm!='dial')]=K
    e=np.zeros((H,W),bool); st2=np.zeros((H,W),bool)
    for ax in(0,1): e|=key!=np.roll(key,1,ax); st2|=np.abs(dep-np.roll(dep,1,ax))>.035
    q=E(~(e&~st2)); out[q<line*.36+w*.5]=K; q=E(~st2); out[q<line*.50+w*.6]=K; out[(nm=='eye')&(q>5)]=np.array(C['eye'])
    inn=E(body); out[inn<line*.75]=K; o=E(~body); al=np.where(o<ring*.55+.0,1.,0.); out[~body]=K; al2=(o>=ring*.55)&(o<ring*1.35); out[al2]=IV; al[al2]=1
    return Image.fromarray(np.dstack([out,al*255]).clip(0,255).astype('u1'))
