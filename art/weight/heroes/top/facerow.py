import sys,ink2; from multiprocessing import Pool
T=dict(diver=(74,163,255),ringer=(222,206,80),clock=(70,190,128),convict=(228,224,216),saw=(172,120,240))
def go(n): ink2.ink('r/%s_f'%n,T[n]).save('r/%s_f.png'%n)
if __name__=='__main__':
    with Pool(4) as p: p.map(go,T)
