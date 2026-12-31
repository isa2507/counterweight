# tmap.py выход.gd men.bin kit_1.bin ... : места рисунков в листах - прямо в скрипт игры
import sys, base64
out=sys.argv[1]; b=lambda p: base64.b64encode(open(p,'rb').read()).decode()
s='class_name TallMap\n## Собрано art/weight/print/tmap.py, руками не править. Числа int16: x y w h в листе и левый верх от подошв.\n'
s+='const MEN := "%s"\nconst KITS := {%s}\n'%(b(sys.argv[2]),', '.join('%s: "%s"'%(a.split('=')[0],b(a.split('=')[1])) for a in sys.argv[3:]))
open(out,'w').write(s); print(len(s))
