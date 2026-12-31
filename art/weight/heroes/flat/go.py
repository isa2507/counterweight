import ink3
T=dict(diver=(74,163,255),ringer=(214,210,87),clock=(85,196,140),convict=(228,224,216),saw=(180,135,242))
for n in T: ink3.ink('r/'+n,T[n]).save('r/%s.png'%n)
