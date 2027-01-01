# sheet.py выход кадры… : раскадровка, чтобы посмотреть глазами
import sys
from PIL import Image
f=sys.argv[2:]; n=8; w=240; o=Image.new('RGB',(n*w,w*((len(f)+n-1)//n)),(200,127,96))
for i,x in enumerate(f): m=Image.open(x).convert('RGBA').resize((w,w)); o.paste(m,(i%n*w,i//n*w),m)
o.save(sys.argv[1])
