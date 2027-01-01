import sys,glob,os
from PIL import Image,ImageDraw
d,o,c=sys.argv[1],sys.argv[2],int(sys.argv[3]); f=sorted(glob.glob(d)); I=[Image.open(x).convert('RGB') for x in f]; w,h=I[0].size
A=Image.new('RGB',(w*c,h*((len(I)+c-1)//c)))
for i,(im,n) in enumerate(zip(I,f)): A.paste(im,(i%c*w,i//c*h)); ImageDraw.Draw(A).text((i%c*w+8,i//c*h+6),os.path.basename(n),fill=(255,255,0))
A.save(o)
