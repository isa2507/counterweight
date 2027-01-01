# pack.py архив.zip : перепаковать плотнее без потерь (libdeflate, 12). Mac-сборка больше 100 МБ и едет на GitHub двумя кусками.
import os, sys, struct, zipfile, zlib
LIMIT = 158 * 1024 * 1024      # выкладывается двумя кусками по 80 МБ (pc/release.sh)
path = sys.argv[1]; tmp = path + '.new'
try: import deflate
except ImportError: sys.exit('нужен пакет: python3 -m pip install deflate')
old = zipfile.ZipFile(path); tail = b''; count = 0
with open(tmp, 'wb') as out:
    for i in old.infolist():
        data = old.read(i); name = i.filename.encode(); body = bytes(deflate.deflate_compress(data, 12)) if data else b''; how = 8
        if len(body) >= len(data): body, how = data, 0
        d = i.date_time; t = d[3] << 11 | d[4] << 5 | d[5] // 2; day = (d[0] - 1980) << 9 | d[1] << 5 | d[2]
        head = struct.pack('<HHHHHIIIHH', 20, 0x800, how, t, day, zlib.crc32(data), len(body), len(data), len(name), 0); at = out.tell()
        out.write(b'PK\3\4' + head + name + body); count += 1
        tail += b'PK\1\2' + struct.pack('<BB', 20, i.create_system) + head + struct.pack('<HHHII', 0, 0, 0, i.external_attr, at) + name
    at = out.tell(); out.write(tail + b'PK\5\6' + struct.pack('<HHHHIIH', 0, 0, count, count, len(tail), at, 0))
new = zipfile.ZipFile(tmp)
for a, b in zip(old.infolist(), new.infolist(), strict=True):
    assert (a.filename, a.external_attr) == (b.filename, b.external_attr) and old.read(a) == new.read(b), a.filename
was, now = os.path.getsize(path), os.path.getsize(tmp)
os.replace(tmp, path); print('архив %s: было %d, стало %d' % (os.path.basename(path), was, now))
if now >= LIMIT: sys.exit('больше 158 МБ: два куска не влезут в GitHub')
