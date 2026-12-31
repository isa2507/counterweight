import ink2; from PIL import Image
T=[(74,163,255),(214,210,87),(85,196,140),(228,224,216),(180,135,242),(233,134,196)]
W=Image.new('RGBA',(2000,900),(94,60,52,255))
for k,n in enumerate(['diver','ringer','clock','convict','saw','diverB','b_mine','b_bell','b_clock','b_convict','b_saw']):
    im=ink2.ink('r/'+n,T[k%6]); im.save('r/%s.png'%n); s=560 if k<6 else 330; im=im.resize((s,s),Image.LANCZOS); W.alpha_composite(im,(-60+k*325,0) if k<6 and k*325-60>=0 else (0,0) if k==0 else (60+(k-6)*360,570))
W.convert('RGB').save('row.jpg',quality=92)
