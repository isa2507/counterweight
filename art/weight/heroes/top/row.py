import ink2; from PIL import Image; from multiprocessing import Pool
T=[(74,163,255),(222,206,80),(70,190,128),(228,224,216),(172,120,240)]
def go(a):
    k,n=a; ink2.ink('r/'+n,T[k%5]).save('r/%s.png'%n)
    if n[:2]=='b_': ink2.ink('r/'+n,T[k%5],heat=(255,128,26)).save('r/%s_hot.png'%n)
if __name__=='__main__':
    with Pool(4) as p: p.map(go,enumerate(['diver','ringer','clock','convict','saw','b_mine','b_bell','b_clock','b_convict','b_saw']))
