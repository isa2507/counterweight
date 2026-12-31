# tcomp.py : собрать бойца из частей ровно так, как это делает игра (weight/tall.gd)
import json, os, sys, math, numpy as np
from PIL import Image
P_=os.environ.get('OB_P','/tmp/claude-0/s/708568244548/scratchpad/ob/p/')
_C={}
def get(n):
    if n not in _C:
        J=json.load(open(P_+n+'.json')); _C[n]=(np.asarray(Image.open(P_+n+'.png')).astype(np.float32)/255,J['x'],J['y'])
    return _C[n]
BODY=[0,1,2,3,0]
def seq(d,ld,leg,suit,helm,pose,cape,plates=()):
    s=math.sin(d*math.tau/16); c=math.cos(d*math.tau/16)                       # куда смотрит: s>0 - к зрителю. Плечо q (+1) в сторону (-s,c)*q... y плеча = q*c*-1
    near=1 if -c>0.01 else -1 if -c<-.01 else 0                                # какое плечо ближе к зрителю: у q=+1 экранный y = -cos
    up=1 if pose=='wind' else 0
    arm=lambda q:('armR' if q>0 else 'armL')+'_%s_%02d'%(pose,d)
    pad=lambda q:'pad%d%s_%d_%02d'%(suit,'R' if q>0 else 'L',up if q>0 else 0,d)
    body='body%d_0_%02d'%(BODY[suit],d); cp='cape_%d_%02d'%(cape,d); lg='legs_%s_%02d'%(leg,ld); fl='flap_0_%02d'%d; hl='helm%d_0_%02d'%(helm,d)
    pl={k:'plate_%d_%02d'%(k,d) for k in plates}; far=[k for k in plates if math.sin(d*math.tau/16+math.radians(-39+39*k)*1)<-.05]
    out=[pl[k] for k in far]
    if s>.2: out+=[cp,lg]
    else: out+=[fl,lg]
    if near==0: near=1
    if abs(c)<.01: out+=[body,arm(-1),arm(1)]
    else: out+=[arm(-near),body]
    if s>.2: out+=[fl]
    else: out+=[cp]
    if abs(c)>=.01: out+=[arm(near)]
    if s>.2 or True: out+=[pad(-near)]
    out+=[hl,pad(near)] if abs(c)>.3 else [pad(near),hl]
    out+=[pl[k] for k in plates if k not in far]
    return out
def man(d,ld,leg,suit,helm,pose,cape,col,plates=(),N=560,bg=None):
    fr=np.zeros((N,N,4),np.float32); cx,cy=N//2,N*4//5
    for n in seq(d,ld,leg,suit,helm,pose,cape,plates):
        if not os.path.exists(P_+n+'.json'): continue
        A,x,y=get(n); q=A.copy()
        if n.startswith(('cape','flap')): q[...,:3]*=np.array(col)/255
        t=fr[cy+y:cy+y+q.shape[0],cx+x:cx+x+q.shape[1]]; a=q[...,3:]; t[...,:3]=q[...,:3]*a+t[...,:3]*(1-a); t[...,3:]=a+t[...,3:]*(1-a)
    fr[...,:3]=np.where(fr[...,3:]>.003,fr[...,:3]/np.maximum(fr[...,3:],.003),0); return Image.fromarray((fr.clip(0,1)*255+.5).astype('u1'))
TEAM=[(74,163,255),(85,196,140),(214,210,87),(180,135,242),(228,224,216),(233,134,196),(53,198,204),(169,143,110)]
if __name__=='__main__':                              # tcomp.py выход доспех шлем поза ноги плащ пластины
    o,suit,helm,pose,leg,cape=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]),sys.argv[4],sys.argv[5],int(sys.argv[6]); plates=[int(x) for x in sys.argv[7]] if len(sys.argv)>7 else []
    c=300; w=Image.new('RGBA',(c*8,(c+60)*2),(94,60,52,255))
    for d in range(16): im=man(d,d,leg,suit,helm,pose,cape,TEAM[0],plates); im=im.crop((280-c//2,448-c+30,280+c//2,448+90)); w.alpha_composite(im,(d%8*c,d//8*(c+60)))
    w.convert('RGB').save(o,quality=92)
