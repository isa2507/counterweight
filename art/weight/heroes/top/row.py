import ink2; from PIL import Image
T=[(74,163,255),(214,210,87),(85,196,140),(228,224,216),(180,135,242)]
for k,n in enumerate(['diver','ringer','clock','convict','saw','b_mine','b_bell','b_clock','b_convict','b_saw']): ink2.ink('r/'+n,T[k%5]).save('r/%s.png'%n)
