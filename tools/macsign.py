# macsign.py архив: подписана ли программа для Mac так, чтобы открыться на Apple Silicon
import sys, zipfile, struct, plistlib, hashlib, base64
z = zipfile.ZipFile(sys.argv[1]); base = 'Counterweight.app/Contents/'
info = plistlib.loads(z.read(base + 'Info.plist')); print({k: info.get(k) for k in ['CFBundleIdentifier', 'CFBundleShortVersionString', 'CFBundleVersion', 'CFBundleExecutable', 'CFBundleName', 'CFBundleDisplayName', 'LSMinimumSystemVersion', 'NSHighResolutionCapable', 'LSApplicationCategoryType']})
i = z.getinfo(base + 'MacOS/Counterweight'); print('права', oct(i.external_attr >> 16))
b = z.read(i); magic, n = struct.unpack('>II', b[:8]); assert magic == 0xcafebabe, hex(magic)
for k in range(n):
    cpu, sub, off, size, al = struct.unpack('>IIIII', b[8 + 20 * k:28 + 20 * k]); s = b[off:off + size]
    m, c, cs, ft, nc, sc, fl, r = struct.unpack('<IiiIIIII', s[:32]); p = 32; sig = None
    for _ in range(nc):
        cmd, l = struct.unpack('<II', s[p:p + 8])
        if cmd == 0x1d: sig = struct.unpack('<II', s[p + 8:p + 16])
        p += l
    name = {0x1000007: 'Intel', 0x100000c: 'Apple Silicon'}.get(cpu, hex(cpu))
    if not sig: print(name, 'НЕТ подписи'); continue
    blob = s[sig[0]:sig[0] + sig[1]]; mg, ln, cnt = struct.unpack('>III', blob[:12]); parts = [struct.unpack('>II', blob[12 + 8 * q:20 + 8 * q]) for q in range(cnt)]
    for t, o in parts:
        mm, ll = struct.unpack('>II', blob[o:o + 8])
        if mm == 0xfade0c02:      # каталог кода: хеши страниц
            ver, flags, ho, io, ns, nh, lim = struct.unpack('>IIIIIII', blob[o + 8:o + 36]); hs, ht, pl, ps = struct.unpack('BBBB', blob[o + 36:o + 40]); page = 1 << ps; f = {1: hashlib.sha1, 2: hashlib.sha256}[ht]
            bad = sum(f(s[q * page:min((q + 1) * page, lim)]).digest()[:hs] != blob[o + ho + q * hs:o + ho + (q + 1) * hs] for q in range(nh))
            res = blob[o + ho - 3 * hs:o + ho - 2 * hs]; rr = f(z.read(base + '_CodeSignature/CodeResources')).digest()[:hs] == res
            pi = blob[o + ho - hs:o + ho] == f(z.read(base + 'Info.plist')).digest()[:hs]
            print(name, 'sha%d' % (1 if ht == 1 else 256), 'страниц', nh, 'плохих', bad, 'флаги', hex(flags), 'ресурсы сходятся', rr, 'Info.plist сходится', pi)
cr = plistlib.loads(z.read(base + '_CodeSignature/CodeResources'))
for f, h in cr['files2'].items():
    w = h['hash2'] if isinstance(h, dict) and 'hash2' in h else None
    if w: print(f, 'сходится' if hashlib.sha256(z.read(base + f)).digest() == w else 'НЕ СХОДИТСЯ')
print('всего файлов', len(z.namelist()))
