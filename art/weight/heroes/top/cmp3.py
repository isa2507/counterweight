from PIL import Image,ImageDraw,ImageFont
f=ImageFont.truetype('/home/user/counterweight/assets/weight/menu/SofiaBlack.ttf',44)
a=Image.open('../st/now.png').convert('RGB').resize((1920,1080),Image.LANCZOS); b=Image.open('kadr.png').convert('RGB').resize((1920,1080),Image.LANCZOS)
W=Image.new('RGB',(1920,1590),(20,15,15)); d=ImageDraw.Draw(W)
for k,(t,i) in enumerate((('Сейчас в игре',a),('Новые объёмные, вид тот же',b))): d.text((30,k*795+36),t,font=f,fill=(238,228,204),anchor='lm'); W.paste(i.crop((0,190,1920,905)),(0,k*795+72))
W.save('sravnenie.png')
