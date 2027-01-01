# port2.py ИГРА : из big30 - портреты меню, карточки, лица для значков, ядра для магазина
import sys,os,numpy as np,importlib.util
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
G=sys.argv[1]; WHO='ringer diver clock saw convict porc jester buoy founder stoker gate smith'.split(); B='b_bell b_mine b_clock b_saw b_convict b_porc b_jester b_buoy b_ladle b_coal b_gate b_anvil'.split(); P=G+'/assets/weight/poster/'; R=G+'/assets/weight/rich/'; RED=(206,38,24)
def mod(n): sp=importlib.util.spec_from_file_location(n,n+'.py'); m=importlib.util.module_from_spec(sp); sp.loader.exec_module(m); return m
def keep(f):
    if not os.path.exists(f+'.import'): open(f+'.import','w').write('[remap]\n\nimporter="keep"\n')
def job(q):
    k,w=q; I=mod('ink')
    if k=='man':                                      # рисунок в 2 раза крупнее листа, потом сжать
        im=I.ink('big30/%s_5'%w,RED,430); n=im.width; return k,w,im.crop([int(n*v) for v in(.115,.14,.895,.92)]).resize((1000,1000),Image.LANCZOS)
    if k=='face':
        im=I.ink('big30/f_%s_6'%w,RED,330); b=im.getbbox(); n=512; im=im.resize((n,n),Image.LANCZOS); y,x=np.mgrid[0:n,0:n]; d=np.hypot(x-256,y-256); q=np.asarray(im).copy(); q[(d>236)&(y>256),3]=0      # голова может торчать вверх, низ срезан кругом
        disc=np.zeros((n,n,4),'u1'); disc[d<250]=(236,226,203,255); disc[d<242]=(22,17,17,255); disc[d<232]=(52,42,44,255); return k,w,Image.alpha_composite(Image.fromarray(disc),Image.fromarray(q)).resize((256,256),Image.LANCZOS)
    im=I.ink('big30/%s_17'%w,RED,430); b=im.getbbox(); s=max(b[2]-b[0],b[3]-b[1])*1.04; x,y=(b[0]+b[2])/2,(b[1]+b[3])/2; return k,w,im.transform((400,400),Image.EXTENT,(x-s/2,y-s/2,x+s/2,y+s/2),Image.BICUBIC)
if __name__=='__main__':
    L=[('man',w) for w in WHO]+[('face',w) for w in WHO]+[('ball',b) for b in B]; L=[q for q in L if os.path.exists('big30/'+{'man':'%s_5','face':'f_%s_6','ball':'%s_17'}[q[0]]%q[1]+'_s.png')]
    with ProcessPoolExecutor(4) as ex: D={(k,w):im for k,w,im in ex.map(job,L)}
    bust=Image.new('RGBA',(1600,1200)); head=Image.new('RGBA',(1024,768)); shot=Image.new('RGBA',(1600,1200))
    for im,f in((bust,P+'busts.webp'),(head,R+'heads.webp'),(shot,P+'shots.webp')): im.paste(Image.open(f).convert('RGBA'),(0,0))      # чего сейчас не рисовали, остаётся прежним
    for i,w in enumerate(WHO):
        if ('man',w) in D: im=D['man',w]; f=P+'hero_%s.webp'%w; im.save(f,quality=90,method=6); keep(f); b=im.getbbox(); s=max(b[2]-b[0],b[3]-b[1])*1.03; x,y=(b[0]+b[2])/2,(b[1]+b[3])/2; bust.paste(im.transform((800,800),Image.EXTENT,(x-s/2,y-s/2,x+s/2,y+s/2),Image.BICUBIC).resize((400,400),Image.LANCZOS),(i%4*400,i//4*400))
        if ('face',w) in D: head.paste(D['face',w],(i%4*256,i//4*256))
        if ('ball',B[i]) in D: shot.paste(D['ball',B[i]],(i%4*400,i//4*400))
    for im,f in((bust,P+'busts.webp'),(head,R+'heads.webp'),(shot,P+'shots.webp')): im.save(f,quality=90,method=6); keep(f); print(f,os.path.getsize(f)//1024)
