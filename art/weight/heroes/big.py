from PIL import Image,ImageDraw,ImageFont
f=ImageFont.truetype('/home/user/counterweight/assets/weight/menu/SofiaBlack.ttf',54); W=Image.new('RGBA',(2500,860),(94,60,52,255)); d=ImageDraw.Draw(W)
for k,(n,b,t) in enumerate([('diver','b_mine','Водолаз'),('ringer','b_bell','Звонарь'),('clock','b_clock','Часовщик'),('convict','b_convict','Каторжник'),('saw','b_saw','Пильщик')]):
    a=Image.open('r/%s.png'%n).resize((730,730),Image.LANCZOS); c=Image.open('r/%s.png'%b).resize((430,430),Image.LANCZOS); x=250+k*500; L=Image.new('RGBA',W.size); L.paste(a,(x-400,10)); W.alpha_composite(L); L=Image.new('RGBA',W.size); L.paste(c,(x-75,370)); W.alpha_composite(L); d.text((x,800),t,font=f,fill=(238,228,204),anchor='mm')
W.convert('RGB').save('krupno.png')
