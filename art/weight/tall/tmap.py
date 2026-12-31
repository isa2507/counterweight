# tmap.py выход.gd men.bin 1=kit_1.bin ... BIG=giant.bin : места рисунков в листах - прямо в скрипт игры
import sys, base64
out=sys.argv[1]; b=lambda p: base64.b64encode(open(p,'rb').read()).decode()
s='class_name TallMap\n## Собрано art/weight/tall/tmap.py, руками не править. Числа int16: x y w h в листе и левый верх от подошв.\n'
big=[a.split('=')[1] for a in sys.argv[3:] if a.startswith('BIG=')]; rest=[a for a in sys.argv[3:] if not a.startswith('BIG=')]
if big: s+='const BIG := "%s"\n'%b(big[0])
s+='const MEN := "%s"\nconst KITS := {%s}\n'%(b(sys.argv[2]),', '.join('%s: "%s"'%(a.split('=')[0],b(a.split('=')[1])) for a in rest))
open(out,'w').write(s); print(len(s))
