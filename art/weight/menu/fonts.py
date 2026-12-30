# узкий шрифт заголовков: Sofia Sans Extra Condensed (OFL), два неизменных начертания с русскими формами букв
import os, sys
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from fontTools.subset import Subsetter, Options
# исходник: github.com/google/fonts, ofl/sofiasansextracondensed/SofiaSansExtraCondensed[wght].ttf
src=sys.argv[1]; A=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../../assets/weight/menu/')
for name,w in(('SofiaBold',700),('SofiaBlack',900)):
    f=instantiateVariableFont(TTFont(src),{'wght':w}); order=set(f.getGlyphOrder())
    for t in f['cmap'].tables:                    # по умолчанию в шрифте болгарские Л и Д
        for u,g in list(t.cmap.items()):
            if g+'.loclRUS' in order: t.cmap[u]=g+'.loclRUS'
    o=Options(); o.layout_features=['kern','mark','ccmp']; o.name_IDs=['*']; o.notdef_outline=True
    s=Subsetter(o); s.populate(unicodes=list(range(0x20,0x7f))+list(range(0xa0,0x100))+list(range(0x400,0x460))+[0x2013,0x2014,0x2018,0x2019,0x201c,0x201d,0x201e,0x2026,0x2022,0x2190,0x2192,0x2212,0x2116,0x20bd,0x2039,0x203a]); s.subset(f); f.save(A+name+'.ttf'); print(name,os.path.getsize(A+name+'.ttf')//1024,'КБ')
