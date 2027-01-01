# danceink.py кадры *_c.png : печать и уменьшение до клетки листа
import sys,os
from PIL import Image
import ink
for p in sys.argv[1:]:
    b=p[:-6]; im=ink.ink(b,(206,38,24),215*int(os.environ.get('RES','640'))/640); im.resize((int(os.environ.get('CELL','320')),)*2,Image.LANCZOS).save(b+'.png')
    for q in('_c.png','_d.png','_i.png','_s.png','.json'): os.remove(b+q)
