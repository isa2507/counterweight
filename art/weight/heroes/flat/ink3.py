import ink2,json,numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt as E, gaussian_filter as G
def ink(path,team):
    c,d,i=[np.asarray(Image.open(path+k).convert('RGBA')).astype(np.float32) for k in('_c.png','_d.png','_i.png')]; N=json.load(open(path+'.json')); a=c[...,3]/255; body=(a>.5)&(i[...,3]>127)
    nr=E(~body,return_distances=False,return_indices=True); key=(i[...,0]*256+i[...,1]).astype(int)[nr[0],nr[1]]; mi=((i[...,2]-4)/8).round().astype(int).clip(0,len(N)-1)[nr[0],nr[1]]; dep=(d[...,0]/255)[nr[0],nr[1]]; nm=np.array(N)[mi]
    s=G((c[...,:3].mean(-1)/255/np.maximum(a,.02))[nr[0],nr[1]],9)                 # только крупная форма, без мелкой лепки
    H,W=a.shape; yy,xx=np.mgrid[0:H,0:W]; pal=np.array([[x*.74 for x in team] if n=='team' else ink2.C[n] for n in N],float); out=pal[mi]
    st=18; ph=(yy/st)%1; tri=1-np.abs(ph*2-1); j=(yy//st).astype(int); jit=.6+.6*((j*7919)%13)/13; q=(s<.36+.34*jit*tri**1.7)&(nm!='eye')&(nm!='dial'); out[q]=ink2.K
    e=np.zeros((H,W),bool); f=np.zeros((H,W),bool)
    for ax in(0,1): e|=mi!=np.roll(mi,1,ax); f|=np.abs(dep-np.roll(dep,1,ax))>.03
    out[(E(~(e|f))<4.2)&(nm!='eye')]=ink2.K; inn=E(body); out[inn<5]=ink2.K; o=E(~body); al=np.where(o<4,1.,0.); out[~body]=ink2.K; r=(o>=4)&(o<8); out[r]=(150,118,96); al[r]=1
    return Image.fromarray(np.dstack([out,al*255]).clip(0,255).astype('u1'))
