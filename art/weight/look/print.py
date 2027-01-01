# print.py вход выход.png точек_на_клетку : штрих и контур как у бойцов, свои краски станков
import sys,os; HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE+'/../heroes/make')
import ink as I
I.C.update(cast=(78,82,88),paint=(70,108,102),brick=(134,78,62),steel_=(158,164,166),plank=(128,98,68),plank2=(112,84,58),valve=(150,58,52),warn=(214,120,52),hotpit=(92,38,26),ember=(150,62,36),rustb=(128,82,58),copper=(164,98,66),brass=(206,180,128))
I.ink(sys.argv[1],(74,163,255),int(sys.argv[3])*1.55).save(sys.argv[2])
