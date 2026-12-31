# two.py выход папка_частей... : одни и те же бойцы разными фигурами, строка на папку, в одном масштабе поля
import sys, os; from PIL import Image
import tcomp
o=sys.argv[1]; rows=[a.split('=') for a in sys.argv[2:]]; C=330; W=Image.new('RGBA',(C*8,C*len(rows)),(94,60,52,255))
for r,(p,k) in enumerate(rows):
    tcomp.P_=p+'/'; tcomp._C.clear(); x=0
    for suit,helm in((0,0),(1,3),(2,5)):
        for d in((4,6) if suit else (4,2,6,12)):
            im=tcomp.man(d,d,'idle',suit,helm,'idle',0,tcomp.TEAM[[0,2,3][suit]],N=900); k_=float(k); im=im.resize((round(im.size[0]*k_),)*2,Image.LANCZOS); n=im.size[0]; cx,cy=n//2,n*4//5
            t=Image.new('RGBA',W.size); t.paste(im,(x*C+C//2-cx,r*C+C-40-cy)); W.alpha_composite(t.crop((x*C,r*C,x*C+C,r*C+C)),(x*C,r*C)); x+=1
W.convert('RGB').save(o,quality=92)
