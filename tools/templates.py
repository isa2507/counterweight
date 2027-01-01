# достаёт из большого архива шаблонов Godot только нужное: Windows, macOS, сайт
import urllib.request, zipfile, io, os, time
U='https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz'
class R(io.RawIOBase):
    def __init__(s):
        r=urllib.request.urlopen(urllib.request.Request(U,method='HEAD')); s.u=r.url; s.n=int(r.headers['Content-Length']); s.p=0; s.t=time.time()
    def seekable(s): return True
    def readable(s): return True
    def tell(s): return s.p
    def seek(s,o,w=0): s.p=[o,s.p+o,s.n+o][w]; return s.p
    def readinto(s,b):
        if s.p>=s.n: return 0
        e=min(s.n,s.p+len(b))-1
        for k in range(5):
            try:
                if time.time()-s.t>200: s.u=urllib.request.urlopen(urllib.request.Request(U,method='HEAD')).url; s.t=time.time()
                d=urllib.request.urlopen(urllib.request.Request(s.u,headers={'Range':'bytes=%d-%d'%(s.p,e)}),timeout=60).read(); break
            except Exception as x: print('повтор',x); time.sleep(2)
        b[:len(d)]=d; s.p+=len(d); return len(d)
z=zipfile.ZipFile(io.BufferedReader(R(),8<<20)); D=os.path.expanduser('~/.local/share/godot/export_templates/4.8.stable/'); os.makedirs(D,exist_ok=True)
for i in z.infolist():
    n=os.path.basename(i.filename)
    if n in('version.txt','macos.zip','windows_release_x86_64.exe','windows_release_x86_64_console.exe','web_nothreads_release.zip','web_nothreads_debug.zip') and not os.path.exists(D+n):
        t=time.time()
        with z.open(i) as a, open(D+n+'.part','wb') as b:
            while c:=a.read(4<<20): b.write(c)
        os.replace(D+n+'.part',D+n); print(n,i.file_size,round(time.time()-t,1),'с',flush=True)
