"""Обновление приложения целиком: python3 tests/update.py. Своё хранилище на этом компьютере, настоящие файлы версий.
Проверяем: нет сети, новая версия, второй запуск без сети, битый файл, несобранная версия, версия с вылетом, мусор вместо ответа, зависший сервер."""
import hashlib, http.server, json, os, re, shutil, subprocess, sys, tempfile, threading, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
root = Path(__file__).resolve().parent.parent
tmp = Path(tempfile.mkdtemp(prefix='upd-', dir=os.environ.get('TMP_DIR')))
bad = 0
PRESET = os.environ.get('PRESET', 'Windows')      # на телефоне тот же загрузчик: PRESET=iOS

def make(n, change=None):
    """Файл версии n: копия игры с другим номером и, если надо, с поломкой."""
    d = tmp / f'src{n}'
    d.mkdir()
    for x in ['weight', 'core', 'game', 'assets', 'ios', 'project.godot', 'export_presets.cfg', '.godot']:
        (shutil.copytree if (root / x).is_dir() else shutil.copy)(root / x, d / x)
    edit = lambda f, a, b: (d / f).write_text(re.sub(a, b, (d / f).read_text(), count=1))
    edit('project.godot', r'config/version="\d+"', f'config/version="{n}"')
    edit('weight/menu.gd', r'const VERSION := "\d+"', f'const VERSION := "{n}"')
    if change: change(d)
    out = tmp / f'{n}.pck'
    subprocess.run(['timeout', '60', 'godot', '--headless', '--path', d, '--export-pack', PRESET, out], stdin=subprocess.DEVNULL, capture_output=True)
    assert out.exists(), n
    return out

def fresh_class(d):      # версия с новым классом, которого в установленном приложении нет
    (d / 'weight/novelty.gd').write_text('class_name Novelty\nextends RefCounted\nstatic func word() -> String: return "новый класс виден"\n')
    f = d / 'weight/main.gd'
    f.write_text(f.read_text().replace('	if opt.has("say"): print(', '	if opt.has("say"): print(Novelty.word())\n	if opt.has("say"): print(', 1))
    subprocess.run(['timeout', '60', 'godot', '--headless', '--path', d, '--import'], stdin=subprocess.DEVNULL, capture_output=True)

def broken(d): (d / 'weight/main.gd').write_text((d / 'weight/main.gd').read_text() + '\nfunc oops( -> :\n')
def crash(d):
    f = d / 'weight/main.gd'
    f.write_text(f.read_text().replace('	if opt.has("say"): print(', '	OS.kill(OS.get_process_id())\n	if opt.has("say"): print(', 1))

class Shop(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_GET(self):
        s = self.server
        s.asked.append(self.path)
        if s.hang: time.sleep(s.hang)
        if s.cut and self.path != '/version.json':       # связь рвётся на середине файла
            f = s.files[self.path.lstrip('/')]
            self.send_response(200); self.send_header('Content-Length', str(len(f))); self.end_headers()
            self.wfile.write(f[:len(f) // 2]); self.wfile.flush(); self.connection.close()
            return
        f = s.files.get(self.path.lstrip('/'))
        try:
            self.send_response(200 if f is not None else 404)
            self.send_header('Content-Length', str(len(f or b'')))
            self.end_headers()
            self.wfile.write(f or b'')
        except OSError: pass

def shop(files, hang=0, cut=False):
    s = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Shop)
    s.files, s.hang, s.cut, s.asked = files, hang, cut, []
    threading.Thread(target=s.serve_forever, daemon=True).start()
    return s

def feed(n, pck, **over):
    b = pck.read_bytes()
    v = {'build': n, 'base': 12, 'file': f'game-{n}.pck', 'size': len(b), 'sha256': hashlib.sha256(b).hexdigest(), **over}
    return {'version.json': json.dumps(v).encode(), f'game-{n}.pck': b}

def launch(pck, home, s=None, frames=330):
    url = f'http://127.0.0.1:{s.server_address[1]}/' if s else 'http://127.0.0.1:9/'
    p = subprocess.run(['timeout', '40', 'godot', '--headless', '--main-pack', pck, '--quit-after', str(frames), '--', '--say', '--feed=' + url],
                       stdin=subprocess.DEVNULL, capture_output=True, text=True, env={**os.environ, 'XDG_DATA_HOME': str(home), 'NO_PROXY': '127.0.0.1', 'no_proxy': '127.0.0.1'})
    t = p.stdout + p.stderr
    m = re.search(r'ИГРАЕТ ВЕРСИЯ (\d+) через (\d+)', t)
    return (int(m[1]) if m else None), (int(m[2]) if m else None), t

def ok(what, yes, info=''):
    global bad
    bad += not yes
    print(('  да  ' if yes else 'НЕТ  ') + what + ('' if yes else f'  <- {info}'), flush=True)

here = int(re.search(r'config/version="(\d+)"', (root / 'project.godot').read_text())[1])
N = here + 1
with ThreadPoolExecutor(3) as ex: P = dict(zip(range(here, here + 4), ex.map(lambda a: make(*a), [(here,), (N, fresh_class), (N + 1, broken), (N + 2, crash)])))

def one():
    h = tmp / 'h1'; v, ms, t = launch(P[here], h)
    ok('нет сети: играем в установленную', v == here, t[-300:])
    s = shop(feed(N, P[N])); v, ms, t = launch(P[here], h, s)
    ok('вышла новая: скачалась и открылась в тот же запуск', v == N, (v, t[-400:])); ok('в ней виден новый класс', 'новый класс виден' in t, t[-400:])
    v, ms, t = launch(P[here], h); ok('следующий запуск без сети: новая версия на месте', v == N, (v, t[-300:]))
    s2 = shop(feed(N, P[N])); v, ms, t = launch(P[here], h, s2); ok('та же версия второй раз не качается', v == N and s2.asked == ['/version.json'], s2.asked)
    b = shop(feed(N + 1, P[N + 1], sha256='0' * 64)); v, ms, t = launch(P[here], h, b); ok('файл испорчен по дороге: играем в прежнюю', v == N, v)
    v, ms, t = launch(P[N], h); ok('поставили кабелем ту же или новее: скачанная не мешает', v == N and not list(h.rglob('*.pck')), list(h.rglob('*.pck')))
def two():
    h = tmp / 'h2'; s = shop(feed(N + 1, P[N + 1])); v, ms, t = launch(P[here], h, s)
    ok('версия не собирается: игра говорит об этом, а не вылетает', v is None and 'SCRIPT ERROR' in t, v)
    s.asked.clear(); v, ms, t = launch(P[here], h, s); ok('следующий запуск: прежняя версия, сломанную не качает', v == here and s.asked == ['/version.json'], (v, s.asked))
    s3 = shop(feed(N, P[N], build=N + 9)); v, ms, t = launch(P[here], h, s3); ok('после исправления обновляется дальше', v == N, v)
def three():
    h = tmp / 'h3'; s = shop(feed(N + 2, P[N + 2])); r = [launch(P[here], h, s)[0] for _ in range(4)]
    ok('версия вылетает при запуске: на третий раз вернулась прежняя', r == [None, None, here, here], r)
def four():
    h = tmp / 'h4'
    for name, f in {'страница вместо ответа': b'<!DOCTYPE html><html>', 'пустой ответ': b'', 'не те поля': b'{"build": 99}', 'чужой путь': json.dumps({'build': 99, 'base': 1, 'file': '../../x.pck', 'size': 5, 'sha256': 'a' * 64}).encode(), 'числа строками': b'{"build": [], "size": {}, "file": 5}'}.items():
        v, ms, t = launch(P[here], h, shop({'version.json': f})); ok('мусор: ' + name, v == here and 'SCRIPT ERROR' not in t, t[-300:])
    v, ms, t = launch(P[here], h, shop(feed(N, P[N], base=here + 1))); ok('версия для более новой установки не ставится', v == here, v)
def why(h):
    f = list(h.rglob('state.cfg'))
    m = re.search(r'\[miss\]\s+build=(\d+)\s+why="([^"]*)"', f[0].read_text()) if f else None
    return (int(m[1]), m[2]) if m else None
def five():
    h = tmp / 'h5'
    v, ms, t = launch(P[here], h, shop(feed(N, P[N]), hang=20), 4000); ok('сервер завис: две попытки, потом играем, не дольше 14 секунд', v == here and 11000 < ms < 14000, (v, ms)); ok('причина записана', why(h) == (0, 'нет связи'), why(h))
def six():
    h = tmp / 'h6'
    v, ms, t = launch(P[here], h, shop(feed(N, P[N]), cut=True), 1500); ok('связь оборвалась на середине: играем в прежнюю', v == here, (v, t[-300:])); ok('меню узнает, что не встало и почему', why(h) == (N, 'связь оборвалась'), why(h))
    v, ms, t = launch(P[here], h, shop(feed(N, P[N]), hang=4.5), 1500); ok('медленный ответ: дождались и обновились', v == N, (v, ms)); ok('про неудачу забыли', why(h) is None, why(h))
with ThreadPoolExecutor(3) as ex:
    for f in [ex.submit(x) for x in (one, two, three, four, five, six)]: f.result()
shutil.rmtree(tmp)
print('ИТОГ: всё прошло' if not bad else f'ИТОГ: ошибок {bad}')
sys.exit(min(bad, 1))
