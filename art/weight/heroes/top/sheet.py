# sheet.py : листы для показа, каждый рисунок стоит по середине своей клетки
import numpy as np,fit; from PIL import Image,ImageDraw,ImageFont
F=lambda s:ImageFont.truetype('/home/user/counterweight/assets/weight/menu/SofiaBlack.ttf',s); I=(238,228,204)
N=[('diver','b_mine','Водолаз'),('ringer','b_bell','Звонарь'),('clock','b_clock','Часовщик'),('convict','b_convict','Каторжник'),('saw','b_saw','Пильщик')]
def sheet(rows,out,W=3000,cell=600,h=600,foot=90):
    H=len(rows)*(h+70)+foot; im=Image.new('RGBA',(W,H),(94,60,52,255)); d=ImageDraw.Draw(im)
    for j,(t,p,z) in enumerate(rows):
        y=j*(h+70); d.text((36,y+44),t,font=F(54),fill=I,anchor='lm')
        if j: d.rectangle((0,y-2,W,y+2),fill=(40,28,26,255))
        for k,n in enumerate(N):
            a=Image.open(p(n)); a=a.resize((z,z),Image.LANCZOS); a=a.crop(a.getbbox()); im.alpha_composite(a,(round(cell*(k+.5)-a.size[0]/2),round(y+70+h/2-a.size[1]/2)))
    for k,n in enumerate(N): d.text((cell*(k+.5),H-foot/2),n[2],font=F(50),fill=I,anchor='mm')
    im.convert('RGB').save(out)
sheet([('Бойцы: было',lambda n:'../top/r/%s_f.png'%n[0],900),('Бойцы: стало',lambda n:'r/%s_f.png'%n[0],900)],'boicy.png')
sheet([('Ядра: было',lambda n:'../top/r/%s.png'%n[1],1000),('Ядра: стало',lambda n:'r/%s.png'%n[1],1000),('Ядра: удар набран, внутри горит',lambda n:'r/%s_hot.png'%n[1],1000)],'yadra.png',h=430)
