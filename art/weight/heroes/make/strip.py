# strip.py выход кто_танец… : лента кадров, по строке на танец
import sys,glob
from PIL import Image
R=sys.argv[2:]; w=160; n=12; o=Image.new('RGB',(n*w,w*len(R)),(200,127,96))
for j,r in enumerate(R):
    f=sorted(glob.glob('dn/%s_??.png'%r))
    for i in range(min(n,len(f))): m=Image.open(f[i*len(f)//n if len(f)>n else i]).resize((w,w)); o.paste(m,(i*w,j*w),m)
o.save(sys.argv[1])
