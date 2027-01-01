# путь и деньги: игрок с постоянными долями мест
import random,statistics as T
R=[0,30,65,100,155,215,280,360,450,540,650,760,880,1020,1180,1350]
road={1:(1,0),2:(0,40),3:(0,60),4:(1,0),5:(0,50),6:(0,80),7:(2,0),8:(0,60),9:(0,100),10:(2,0),11:(0,80),12:(0,120),13:(3,0),14:(0,100),15:(5,300)}
P=[30,15,10,5,2,-1,-4,-6];E=[30,16,11,8,5,3,1,0]
def go(win):
    pts=rank=coins=ch=n=0;tr=1;skin=None;allsk=None;legend=None;first=None
    while n<1500 and (allsk is None or tr<22 or legend is None):
        n+=1; w=random.random()<win; pl=0 if w else random.randint(1,7)
        k=random.choice([1,2,3]) if w else random.choice([0,0,1,1])
        pts=max(R[rank],pts+(E if rank<3 else P)[pl]+7*k+3*random.choice([0,1]))
        if w: ch+=1
        while rank<15 and pts>=R[rank+1]:
            rank+=1;a,b=road[rank];ch+=a;coins+=b
        if rank==15 and legend is None: legend=n
        while ch:
            ch-=1
            if tr<22 and random.random()<1/8: tr+=1
            else: coins+=random.choices([15,30,100],[60,30,10])[0]
        if first is None and coins>=150: first=n
        if allsk is None and coins>=1900: allsk=n;coins-=1900
        if allsk and tr<22 and coins>=500: tr+=1;coins-=500
    return first,legend,allsk,n
for w in (.12,.25,.4):
    L=[go(w) for _ in range(300)]; print(w,[T.median([x[i] or 1500 for x in L]) for i in range(4)])
