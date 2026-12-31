from PIL import Image,ImageDraw,ImageFont; import glob
S='/tmp/claude-0/s/708568244548/scratchpad/'; O=S+'bell/out/'; FT=glob.glob('/home/user/counterweight/assets/**/*.ttf',recursive=True)[0]; F=lambda z:ImageFont.truetype(FT,z); BN=(236,226,203)
def cut(log,shot,who,x0,y0,x1,y1):
    L=open(O+'log_%s.txt'%log).read().splitlines(); P=[l.split() for l in L if l.startswith('POS')][0]; X={l.split()[1]:float(l.split()[2]) for l in L if l.startswith('AT')}[who]; im=Image.open(O+'%s_%s.png'%(log,shot)).convert('RGB'); c=im.width/float(P[3]); g=lambda x,y:(round((x-float(P[1]))*c),round((y-float(P[2]))*c)); return im.crop(g(X+x0,14.2+y0)+g(X+x1,14.2+y1))
def sheet(log,items,out,title):
    Zx,Zy=430,640; H=118; w=Image.new('RGB',(Zx*len(items)+20,Zy+H+86),(22,20,21)); d=ImageDraw.Draw(w); d.text((w.width/2,44),title,font=F(40),fill=BN,anchor='mm')
    for i,(k,n,t) in enumerate(items):
        a=cut(log,'now',k,-.80,-.86,1.10,1.97); a=a.resize((Zx-10,Zy),Image.LANCZOS); w.paste(a,(15+i*Zx,86)); d.text((10+i*Zx+Zx/2,86+Zy+36),n,font=F(36),fill=BN,anchor='mm'); d.text((10+i*Zx+Zx/2,86+Zy+82),t,font=F(24),fill=(168,158,142),anchor='mm')
    w.save(S+'out31/'+out)
sheet('sa',[('diver','Водолаз','ядро: морская мина'),('ringer','Звонарь','ядро: колокол'),('clock','Часовщик','ядро: часы'),('saw','Пильщик','ядро: пила'),('convict','Каторжник','ядро: кандальный шар')],'pyatero.png','Пятеро персонажей, снято в самой игре')
sheet('sk',[('ringer','Обычный','старая бронза'),('porc','Фарфор','склеен золотом'),('jester','Шут','бубенцы и колпак'),('buoy','Буй','полосы и фонарь')],'skiny.png','Один персонаж, четыре скина: другая голова и другое ядро')
Image.open(O+'nov_udar.png').convert('RGB').save(S+'out31/boy.png')
