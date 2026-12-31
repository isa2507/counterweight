from PIL import Image,ImageDraw,ImageFont
f=ImageFont.truetype('/home/user/counterweight/assets/weight/menu/SofiaBlack.ttf',50); W=Image.new('RGBA',(2500,1680),(94,60,52,255)); d=ImageDraw.Draw(W)
for j,(t,p,z,foot,h) in enumerate((('Было: объёмный','../chibi4/r/',640,.80,0),('Среднее: объёмная фигура, плоский рисунок','mid/r/',640,.86,0),('2D: рисунок без модели','r/',500,.93,0))):
    d.text((40,j*560+34),t,font=f,fill=(238,228,204),anchor='lm')
    if j: d.rectangle((0,j*560-3,2500,j*560+3),fill=(40,28,26))
    for k,n in enumerate(('diver','ringer','clock','convict','saw')):
        a=Image.open(p+n+'.png').resize((z,z),Image.LANCZOS); L=Image.new('RGBA',W.size); L.paste(a,(250+k*500-z//2,j*560+540-round(z*foot))); W.alpha_composite(L)
W.convert('RGB').save('tri.png')
