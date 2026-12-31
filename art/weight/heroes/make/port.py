# port.py : большие рисунки для меню, печать крупно
import sys,os,shutil; sys.argv=[sys.argv[0]]+sys.argv[1:]
import importlib.util; sp=importlib.util.spec_from_file_location('ink','ink.py'); m=importlib.util.module_from_spec(sp); sp.loader.exec_module(m)
for a in sys.argv[1:]:
    src,unit,out=a.split(','); m.ink(src,(206,38,24),float(unit)).save(out)
