class_name Weight
extends RefCounted
## Правила боя «Противовес»: у каждого своё ядро на цепи, арена забита ящиками и котлами.
## Без графики, только целые числа: одинаковый ввод и одинаковый seed дают одинаковый матч.

const TPS := 60
const U := 10000              # единиц в клетке
const W := 15
const H := 9
const N := 4096               # делений в полном круге
const Q := N / 4
const ONE := 16384            # единица таблицы синусов
const T1 := 1 << 20           # доля тика при расчёте отскоков
const PLAYERS := 4
const CR := 3000              # радиус ядра
const PR := 3600              # радиус бойца
const BR := 3500              # половина бойца при проходе между ящиками
const FULL := 3000            # предел накала
enum { SPEED, HEAT, CHAIN, SHIELD, PLATE, SKULL } # что выпадает: ход, жар, цепь, щит, починка, череп
enum { FREE, PILLAR, CRATE, CRACK, BOILER, LIT }  # что стоит в клетке
enum { HOME, SPIN, FLY, LIE, BACK, LOOSE }        # ядро: у ног, на дуге, брошено, лежит, рвётся назад, сорвано с цепи

## Всё, что подбираем на тестах. Скорости в сотых клетки в секунду, время в тиках, длины в единицах.
const RULES := {
	"seed": 0,
	"map": -1,                 # -1 выбирает seed
	"hp": 6,
	"walk": 420,
	"carry": 90,               # % скорости, пока крутишь
	"spin": [300, 390],        # градусов в секунду: холодное и раскалённое
	"radius": [12000, 14500],  # длина дуги: холодное и раскалённое
	"heat": 9,                 # накал за тик на дуге: до белого 4,6 с, с тремя жарами 3,2
	"warm": 1300,              # с этого накала удар снимает два деления
	"white": 2500,             # добела: удар убивает
	"over": 55,                # передержал белое - срывается само
	"crate": 900,              # накал, который забирает целый ящик
	"fly": [680, 1150],
	"range": [42000, 50000, 58000, 66000],   # дальность броска по уровням цепи
	"grow": 700,               # прибавка к дуге за уровень цепи
	"bounces": 2,
	"poke": 14,                # отпустил быстрее - короткий тычок туда, куда смотришь
	"assist": 120,             # доводка броска на врага, в делениях круга (около 10 градусов)
	"back": 1250,
	"back_heat": 800,
	"carry_heat": 500,         # поймал возврат, не отпуская кнопку - ядро уже тёплое
	"parry": 9,                # перехват: нажать не раньше чем за столько тиков до пролёта
	"parry_reach": 14000,
	"bonus": 500,
	"margin": 350,             # при меньшей разнице накала сшибка вничью
	"forge": 200,              # через столько тиков сорванная цепь скуётся сама
	"safe": 150,               # неуязвимость после удара
	"fuse": 48,                # котёл шипит
	"chain_fuse": 12,          # котёл, задетый взрывом
	"blast": 3,                # длина струй в клетках
	"blast_dmg": 2,
	"curse": 420,
	"fume": 16000,             # брошенное ядро разбило череп: облако проклинает всех в этом радиусе
	"run_up": [100, 107, 114, 121],
	"heat_up": [100, 115, 130, 145],
	"fill": 90,                # % клеток с ящиками
	"items": true,
	"blocks": true,
	"supply": [15 * 60, 6 * 60],   # первый подвоз и промежуток
	"press": [60, 75, 90, 105],     # секунды, когда борта сдвигаются
	"last": true,              # после последнего сдвига каждый удар сильнее на деление
	"limit": 180,
}
const PRESS := [Vector2i(0, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 2), Vector2i(4, 2)]
const ORDER := [[0, 1, 2, 3], [0, 1, 3, 2], [0, 2, 1, 3], [0, 2, 3, 1], [0, 3, 1, 2], [0, 3, 2, 1], [1, 0, 2, 3], [1, 0, 3, 2], [1, 2, 0, 3], [1, 2, 3, 0], [1, 3, 0, 2], [1, 3, 2, 0], [2, 0, 1, 3], [2, 0, 3, 1], [2, 1, 0, 3], [2, 1, 3, 0], [2, 3, 0, 1], [2, 3, 1, 0], [3, 0, 1, 2], [3, 0, 2, 1], [3, 1, 0, 2], [3, 1, 2, 0], [3, 2, 0, 1], [3, 2, 1, 0]]
const WARN := 3 * TPS
const MOVE := 60
const DROP := 80              # подвоз: тень видна столько тиков до падения
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const STARTS: Array[Vector2i] = [Vector2i(5000, 5000), Vector2i(145000, 85000), Vector2i(145000, 5000), Vector2i(5000, 85000)]
## Четверть поля: [колонны, котлы]. Остальные три четверти - отражения, поэтому углы равны.
const MAPS := [
	[[Vector2i(2, 2), Vector2i(5, 2), Vector2i(7, 3), Vector2i(3, 4)], [Vector2i(4, 1), Vector2i(5, 4), Vector2i(7, 4)]],
	[[Vector2i(1, 3), Vector2i(3, 1), Vector2i(5, 3), Vector2i(7, 1)], [Vector2i(5, 1), Vector2i(3, 3), Vector2i(7, 4)]],
	[[Vector2i(3, 2), Vector2i(6, 1), Vector2i(6, 4), Vector2i(1, 4)], [Vector2i(4, 3), Vector2i(1, 2), Vector2i(7, 2)]],
]

class Player:
	var id := 0
	var x := 0
	var y := 0
	var vx := 0               # сдвиг за последний тик
	var vy := 0
	var face := 0
	var hp := 3
	var alive := true
	var down := false         # кнопка была нажата
	var core := -1            # какое ядро сейчас на дуге
	var kx := 0
	var ky := 0
	var safe := 0
	var up := [0, 0, 0]
	var shield := false
	var curse := -1           # 0 обратный ход, 1 тяжёлые ноги
	var curse_t := 0
	var curse_cd := 0
	var place := 0
	var kills := 0
	var throws := 0
	var hits := 0
	var crates := 0
	var backs := 0            # попаданий возвратом
	var perfects := 0
	var snaps := 0            # сорвал чужих цепей
	var blasts := 0           # попаданий котлом

class Core:
	var id := 0               # чьё ядро
	var by := 0               # кто его сейчас держит или бросил
	var x := 0
	var y := 0
	var vx := 0
	var vy := 0
	var state := HOME
	var heat := 0
	var r := 0
	var ang := 0
	var dir := 1
	var spun := 0             # тиков на дуге
	var over := 0
	var left := 0             # сколько ещё лететь
	var bounces := 0
	var cd := 0               # пауза между сшибками
	var forge := 0
	var hurt := []            # кого уже задел этим возвратом
	var broke := 0

	func live() -> bool: return state == SPIN or state == FLY or state == BACK

var rules := RULES.duplicate(true)
var map := 0
var cells := PackedByteArray()
var loot := {}                # клетка -> что внутри
var hurt := {}                # клетка -> тик последнего удара
var lit := {}                 # клетка -> {t, by}
var blasts: Array = []        # {cells, t, by}
var items: Array = []         # {x, y, kind, t}
var drops: Array = []         # подвоз в воздухе: {c, kind, loot, t}
var changed := 0              # растёт, когда меняются ящики: сигнал картинке и ботам
var tick := 0
var players: Array[Player] = []
var cores: Array[Core] = []
var supplies := 0
var curses := 0
var x0 := 0
var y0 := 0
var x1 := W * U
var y1 := H * U
var phase := 0
var over := false
var winner := -1
var events: Array = []
var dice := 1
static var SIN := PackedInt32Array()

static func _static_init() -> void:
	for i in N:
		SIN.append(roundi(sin(i * TAU / N) * ONE))

func _init(change := {}) -> void:
	for k in change:
		rules[k] = change[k]
	dice = (int(rules.seed) * 2654435761 + 12345) & 0x7fffffff
	for i in 4: roll(2)
	for i in PLAYERS:
		var p := Player.new()
		p.id = i
		p.x = STARTS[i].x
		p.y = STARTS[i].y
		p.hp = rules.hp
		p.face = angle(W * U / 2 - p.x, H * U / 2 - p.y)
		players.append(p)
		var c := Core.new()
		c.id = i
		c.by = i
		c.x = p.x + (4000 if p.x < W * U / 2 else -4000)
		c.y = p.y
		cores.append(c)
	_build()

func roll(n: int) -> int:                        # свой генератор: одинаков на всех машинах
	dice = (dice * 1103515245 + 12345) & 0x7fffffff
	return (dice >> 12) % n

static func mirrors(v: Vector2i) -> Array:       # клетка и её отражения, без повторов
	var out := [v]
	for q: Vector2i in [Vector2i(W - 1 - v.x, H - 1 - v.y), Vector2i(W - 1 - v.x, v.y), Vector2i(v.x, H - 1 - v.y)]:
		if not out.has(q): out.append(q)
	return out

func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := roll(i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

func _build() -> void:
	cells.resize(W * H)
	map = int(rules.map) if int(rules.map) >= 0 else roll(MAPS.size())
	if not rules.blocks:
		return
	for v: Vector2i in MAPS[map][0]:
		for q: Vector2i in mirrors(v): cells[q.y * W + q.x] = PILLAR
	for v: Vector2i in MAPS[map][1]:
		for q: Vector2i in mirrors(v): cells[q.y * W + q.x] = BOILER
	var own := []
	var shared := []
	for y in 5:
		for x in 8:
			if cells[y * W + x] != FREE or x + y < 2:
				continue
			if roll(100) >= rules.fill and x + y > 2:
				continue
			for q: Vector2i in mirrors(Vector2i(x, y)): cells[q.y * W + q.x] = CRATE
			(shared if x == 7 or y == 4 else own).append(Vector2i(x, y))
	_shuffle(own)
	_shuffle(shared)
	if not rules.items:
		return
	var a := [SPEED, HEAT, CHAIN, [SPEED, HEAT, CHAIN][roll(3)], SHIELD, PLATE, SKULL]
	var b := [HEAT, SPEED, CHAIN]
	for i in mini(a.size(), own.size()):
		for q: Vector2i in mirrors(own[i]): loot[q.y * W + q.x] = a[i]
	for i in mini(b.size(), shared.size()):
		for q: Vector2i in mirrors(shared[i]): loot[q.y * W + q.x] = b[i]

# ---------- числа ----------
static func co(a: int) -> int: return SIN[(a + Q) & (N - 1)]
static func si(a: int) -> int: return SIN[a & (N - 1)]
static func root(v: int) -> int: return int(sqrt(float(v)))
static func per(v: int) -> int: return v * U / (100 * TPS)
static func turn(a: int) -> int: return ((a + N / 2) & (N - 1)) - N / 2   # разница углов, -N/2..N/2

## Угол вектора в делениях круга. Без atan2: таблица одна на всех машинах.
static func angle(x: int, y: int) -> int:
	var a := 0
	if y < 0 or (y == 0 and x < 0):
		a = N / 2
		x = -x
		y = -y
	if x <= 0 and y > 0:
		a += Q
		var t := x
		x = y
		y = -t
	var lo := 0
	var hi := Q
	while hi - lo > 1:
		var m := (lo + hi) >> 1
		if co(m) * y - si(m) * x >= 0: lo = m
		else: hi = m
	return (a + lo) & (N - 1)

func mix(pair: Array, heat: int) -> int:
	return pair[0] + (pair[1] - pair[0]) * heat / FULL

func at(cx: int, cy: int) -> int:                # что в клетке; за бортом - колонна
	if cx < 0 or cy < 0 or cx >= W or cy >= H:
		return PILLAR
	return cells[cy * W + cx]

func empty(cx: int, cy: int) -> bool: return at(cx, cy) == FREE
static func mid(i: int) -> Vector2i: return Vector2i(i % W, i / W) * U + Vector2i(U / 2, U / 2)
static func cell(x: int, y: int) -> int: return clampi(y / U, 0, H - 1) * W + clampi(x / U, 0, W - 1)

func near(p: Player, x: int, y: int, d: int) -> bool:
	return (p.x - x) * (p.x - x) + (p.y - y) * (p.y - y) < d * d

## Сколько делений снимет удар с таким накалом. Добела - сразу насмерть.
func power(heat: int) -> int:
	if heat >= rules.white: return 9
	return (2 if heat >= rules.warm else 1) + (1 if final() else 0)

## Борта сошлись до конца: ядра греются вдвое быстрее, удары сильнее. Бой не должен затянуться.
func final() -> bool:
	return rules.last and phase == PRESS.size() - 1

## Первая преграда для ядра на отрезке: [доля пути, ось, клетка] или [T1 + 1, -1, -1]. Борта - клетка -1.
func cast(x: int, y: int, dx: int, dy: int, skip := {}) -> Vector3i:
	var best := T1 + 1
	var axis := -1
	var what := -1
	if dx != 0:
		var t := ((x1 - CR if dx > 0 else x0 + CR) - x) * T1 / dx
		if t < best and t >= -T1:
			best = maxi(t, 0)
			axis = 0
	if dy != 0:
		var t := ((y1 - CR if dy > 0 else y0 + CR) - y) * T1 / dy
		if t < best and t >= -T1:
			best = maxi(t, 0)
			axis = 1
	const E := 4700 + CR
	for cy in range(maxi(0, (mini(y, y + dy) - CR) / U), mini(H - 1, (maxi(y, y + dy) + CR) / U) + 1):
		for cx in range(maxi(0, (mini(x, x + dx) - CR) / U), mini(W - 1, (maxi(x, x + dx) + CR) / U) + 1):
			var i := cy * W + cx
			if cells[i] == FREE or skip.has(i):
				continue
			var bx := cx * U + U / 2
			var by := cy * U + U / 2
			var ax := -T1 * 100
			var ex := T1 * 100
			var ay := ax
			var ey := ex
			if dx != 0:
				ax = (bx + (-E if dx > 0 else E) - x) * T1 / dx
				ex = (bx + (E if dx > 0 else -E) - x) * T1 / dx
			elif absi(x - bx) >= E:
				continue
			if dy != 0:
				ay = (by + (-E if dy > 0 else E) - y) * T1 / dy
				ey = (by + (E if dy > 0 else -E) - y) * T1 / dy
			elif absi(y - by) >= E:
				continue
			var inn := maxi(ax, ay)
			if inn >= 0 and inn < mini(ex, ey) and inn < best:
				best = inn
				axis = 0 if ax > ay else 1
				what = i
			elif inn < 0 and mini(ex, ey) > 0 and best > 0:      # уже касается блока (на дуге прижалось): отскок сразу
				var side := 0 if E - absi(x - bx) < E - absi(y - by) else 1
				if (dx * (bx - x) if side == 0 else dy * (by - y)) > 0:
					best = 0
					axis = side
					what = i
	return Vector3i(best, axis, what)

## Куда улетит ядро: {pts, end, crates}. Тот же расчёт, что и в полёте.
func path(x: int, y: int, a: int, heat: int, length: int) -> Dictionary:
	var pts := PackedVector2Array([Vector2(x, y)])
	var skip := {}
	var bounces := 0
	var dx := co(a) * length / ONE
	var dy := si(a) * length / ONE
	for n in 24:
		var h := cast(x, y, dx, dy, skip)
		if h.x > T1:
			x += dx
			y += dy
			break
		x += dx * h.x / T1
		y += dy * h.x / T1
		dx -= dx * h.x / T1
		dy -= dy * h.x / T1
		if h.z >= 0 and (cells[h.z] == CRATE or cells[h.z] == CRACK):
			var cost: int = _cost(h.z)
			if heat < cost:
				break
			heat -= cost
			skip[h.z] = true
			continue
		pts.append(Vector2(x, y))
		bounces += 1
		if bounces > rules.bounces:
			break
		if h.y == 0: dx = -dx
		else: dy = -dy
	pts.append(Vector2(x, y))
	return {"pts": pts, "crates": skip.keys()}

func _cost(i: int) -> int:
	return rules.crate if cells[i] == CRATE else int(rules.crate) / 2

func tangent(c: Core) -> int:
	return (c.ang + c.dir * Q) & (N - 1)

func reach(p: Player) -> int:
	return rules.range[p.up[CHAIN]]

## Направление броска: касательная, а если рядом с ней враг - точно на него. Возвращает [угол, кто на прицеле].
func aim(p: Player, c: Core) -> Vector2i:
	var a := tangent(c)
	var best: int = rules.assist
	var out := Vector2i(a, -1)
	for q in players:
		if q == p or not q.alive or q.safe > 10:
			continue
		var dx := q.x - c.x
		var dy := q.y - c.y
		var d := root(dx * dx + dy * dy)
		if d > reach(p) + PR or d < 4000:
			continue
		var b := angle(dx, dy)
		var off := absi(turn(b - a))
		if off >= best:
			continue
		var h := cast(c.x, c.y, dx, dy)               # ящик пробьём, колонна и котёл закрывают
		if h.x < T1 and not (h.z >= 0 and (cells[h.z] == CRATE or cells[h.z] == CRACK) and c.heat >= rules.warm):
			continue
		best = off
		out = Vector2i(b, q.id)
	return out

# ---------- ход матча ----------
func step(inp: Array) -> void:
	events.clear()
	tick += 1
	_press()
	for n in PLAYERS:
		var p := players[ORDER[tick % 24][n]]          # никто не ходит всегда первым, ни в какой паре
		if p.alive:
			_player(p, inp[p.id])
	_apart()
	for c in cores:
		_core(c)
	_clash()
	for c in cores:
		if c.live(): _touch(c)
		if c.state == FLY or c.state == BACK: _burst(c)
	_boil()
	_items()
	_supply()
	_end()

func _press() -> void:
	if phase >= PRESS.size() - 1:
		return
	var t: int = int(rules.press[phase]) * TPS
	if tick == t - WARN:
		events.append({"e": "warn", "n": phase + 1})
	if tick <= t:
		return
	var k := mini(tick - t, MOVE)
	var a: Vector2i = PRESS[phase]
	var b: Vector2i = PRESS[phase + 1]
	x0 = a.x * U + (b.x - a.x) * U * k / MOVE
	y0 = a.y * U + (b.y - a.y) * U * k / MOVE
	x1 = W * U - x0
	y1 = H * U - y0
	for i in cells.size():                         # плита давит всё, что стояло у борта
		var m := mid(i)
		if cells[i] != FREE and (m.x < x0 or m.x > x1 or m.y < y0 or m.y > y1):
			if cells[i] == CRATE or cells[i] == CRACK: events.append({"e": "crush", "x": m.x, "y": m.y})
			_clear(i)
			loot.erase(i)
	items = items.filter(func(it): return it.x > x0 and it.x < x1 and it.y > y0 and it.y < y1)
	if k == MOVE:
		phase += 1
		events.append({"e": "press"})

func _clear(i: int) -> void:
	cells[i] = FREE
	lit.erase(i)
	changed += 1

# ---------- боец ----------
func _player(p: Player, inp: Vector3i) -> void:
	p.safe = maxi(0, p.safe - 1)
	p.curse_cd = maxi(0, p.curse_cd - 1)
	if p.curse >= 0:
		p.curse_t -= 1
		if p.curse_t <= 0: p.curse = -1
	var held := inp.z > 0
	if held and not p.down:
		_button(p)
	p.down = held
	if p.core >= 0 and not held:
		_throw(p, false)
	var sx := clampi(inp.x, -100, 100)
	var sy := clampi(inp.y, -100, 100)
	if p.curse == 0:
		sx = -sx
		sy = -sy
	var l := root(sx * sx + sy * sy)
	if l > 100:
		sx = sx * 100 / l
		sy = sy * 100 / l
	var v: int = per(rules.walk) * rules.run_up[p.up[SPEED]] / 100
	if p.core >= 0: v = v * rules.carry / 100
	if p.curse == 1: v = v * 60 / 100
	var ox := p.x
	var oy := p.y
	_walk(p, sx * v / 100 + p.kx, sy * v / 100 + p.ky)
	p.kx = p.kx * 86 / 100
	p.ky = p.ky * 86 / 100
	if l > 20:
		p.face = angle(sx, sy)
	p.vx = p.x - ox
	p.vy = p.y - oy

func _blocked(x: int, y: int) -> bool:
	for cy in [(y - BR) / U, (y + BR - 1) / U]:
		for cx in [(x - BR) / U, (x + BR - 1) / U]:
			if not empty(cx, cy): return true
	return false

## Ход между ящиками. Упёрся углом - сам соскальзывает в ближайший проход.
func _walk(p: Player, dx: int, dy: int) -> void:
	var x := clampi(p.x + dx, x0 + BR, x1 - BR)
	var y := p.y
	var hx := _blocked(x, y)
	if hx and not _blocked(p.x, y):
		x = p.x
	p.x = x
	y = clampi(p.y + dy, y0 + BR, y1 - BR)
	var hy := _blocked(x, y)
	if hy and not _blocked(x, p.y):
		y = p.y
	p.y = y
	if hx and absi(dx) > absi(dy):
		p.y += _lane(p.x / U, p.y, signi(dx), absi(dx), false)
	elif hy and absi(dy) > absi(dx):
		p.x += _lane(p.y / U, p.x, signi(dy), absi(dy), true)
	if _blocked(p.x, p.y):
		_free(p)

func _lane(along: int, side: int, way: int, v: int, turn: bool) -> int:
	var k := side / U
	var off := side - k * U - U / 2
	for lane: int in [k, k + signi(off)]:
		var ahead := empty(lane, along + way) if turn else empty(along + way, lane)
		var here := empty(lane, along) if turn else empty(along, lane)
		if ahead and here:
			return clampi(lane * U + U / 2 - side, -v, v)
	return 0

## Зажало бортом или упавшим ящиком: ящик ломается, от колонны боец выходит в ближайшую свободную клетку.
func _free(p: Player) -> void:
	var best := 1 << 40
	var to := Vector2i(p.x, p.y)
	for i in cells.size():
		var m := mid(i)
		if cells[i] != FREE or m.x < x0 or m.x > x1 or m.y < y0 or m.y > y1:
			continue
		var d := (m.x - p.x) * (m.x - p.x) + (m.y - p.y) * (m.y - p.y)
		if d < best:
			best = d
			to = m
	p.x += clampi(to.x - p.x, -700, 700)
	p.y += clampi(to.y - p.y, -700, 700)

func _apart() -> void:
	for i in PLAYERS:
		for j in range(i + 1, PLAYERS):
			var a := players[i]
			var b := players[j]
			if not a.alive or not b.alive or not near(a, b.x, b.y, 2 * PR):
				continue
			if (a.curse >= 0) != (b.curse >= 0) and a.curse_cd == 0 and b.curse_cd == 0:
				var from := a if a.curse >= 0 else b       # проклятие передают касанием
				var to := b if a.curse >= 0 else a
				var kind := from.curse
				from.curse = -1
				from.curse_cd = 60
				_curse(to, kind, from.id)
			var dx := b.x - a.x
			var dy := b.y - a.y
			var d := maxi(1, root(dx * dx + dy * dy))
			var k := (2 * PR - d) / 2 + 1
			_walk(a, -dx * k / d, -dy * k / d)
			_walk(b, dx * k / d, dy * k / d)

## Череп под брошенным ядром лопается. Только что выпавший (из ящика под этим же ядром) ещё цел.
func _burst(c: Core) -> void:
	for it: Dictionary in items.duplicate():
		if it.kind != SKULL or it.t < 20 or absi(it.x - c.x) > 6500 or absi(it.y - c.y) > 6500:
			continue
		items.erase(it)
		events.append({"e": "burst", "p": c.by, "x": it.x, "y": it.y})
		for p in players:
			if p.alive and p.curse < 0 and near(p, it.x, it.y, rules.fume):
				_curse(p, curses % 2, c.by)
		curses += 1

func _curse(p: Player, kind: int, from: int) -> void:
	p.curse = kind
	p.curse_t = rules.curse
	p.curse_cd = 60
	events.append({"e": "curse", "p": p.id, "kind": kind, "q": from, "x": p.x, "y": p.y})

# ---------- кнопка ----------
## Чужое ядро, которое пролетит рядом в ближайшие мгновения. Его и перехватит нажатие.
func incoming(p: Player, soon: int) -> int:
	for c in cores:
		if c.by == p.id or (c.state != FLY and c.state != BACK):
			continue
		var dx := p.x - c.x
		var dy := p.y - c.y
		var v2 := maxi(1, c.vx * c.vx + c.vy * c.vy)
		var t := (dx * c.vx + dy * c.vy) / v2
		if t < 0 or t > soon:
			continue
		var mx := dx - c.vx * t
		var my := dy - c.vy * t
		if mx * mx + my * my < int(rules.parry_reach) * int(rules.parry_reach):
			return c.id
	return -1

func _button(p: Player) -> void:
	var i := incoming(p, rules.parry)
	var c := cores[p.id]
	if i >= 0:
		c = cores[i]
		p.perfects += 1
		c.by = p.id
		c.heat = mini(FULL, maxi(c.heat, int(rules.warm)) + int(rules.bonus))
		events.append({"e": "perfect", "p": p.id, "q": c.id, "x": c.x, "y": c.y})
		_tie(p, c)
		return
	match c.state:
		HOME:
			c.heat = 0
			_tie(p, c)
			events.append({"e": "spin", "p": p.id, "x": c.x, "y": c.y})
		FLY, LIE:
			if c.by != p.id:                            # моё ядро сейчас в чужих руках
				events.append({"e": "miss", "p": p.id})
				return
			c.state = BACK
			c.heat = rules.back_heat
			c.hurt = []
			events.append({"e": "back", "p": p.id, "x": c.x, "y": c.y})
		LOOSE, SPIN:
			events.append({"e": "miss", "p": p.id})

func _tie(p: Player, c: Core) -> void:
	c.state = SPIN
	c.dir = 1
	c.ang = angle(c.x - p.x, c.y - p.y)
	c.r = root((c.x - p.x) * (c.x - p.x) + (c.y - p.y) * (c.y - p.y))
	c.spun = 0
	c.over = 0
	c.cd = 0
	p.core = c.id

func _throw(p: Player, slip: bool) -> void:
	var c := cores[p.core]
	var a: int
	var poke: bool = c.spun < rules.poke and c.id == p.id and c.heat < 700
	c.left = reach(p)
	if poke:                                       # быстрый тычок: направление даёт стик
		a = p.face
		c.left = c.left * 65 / 100
		c.x = p.x
		c.y = p.y
	else:
		a = aim(p, c).x
	var v := per(mix(rules.fly, c.heat))
	c.vx = co(a) * v / ONE
	c.vy = si(a) * v / ONE
	c.state = FLY
	c.bounces = 0
	c.broke = 0
	p.core = -1
	p.throws += 1
	events.append({"e": "throw", "p": p.id, "c": c.id, "x": c.x, "y": c.y, "a": a, "heat": c.heat, "slip": slip, "poke": poke})

# ---------- ядра ----------
func _core(c: Core) -> void:
	c.cd = maxi(0, c.cd - 1)
	var own := players[c.id]
	match c.state:
		HOME: _drag(c, own)
		SPIN: _orbit(c, players[c.by])
		FLY: _fly(c)
		BACK: _return(c, own)
		LIE:
			c.heat = maxi(0, c.heat - 40)
			_inside(c)
		LOOSE:
			c.vx = c.vx * 94 / 100
			c.vy = c.vy * 94 / 100
			_slide(c)
			c.forge -= 1
			if own.alive and (c.forge <= 0 or (c.forge < int(rules.forge) - 30 and near(own, c.x, c.y, 8000))):
				c.state = LIE if c.forge <= 0 else HOME
				events.append({"e": "forge", "p": c.id, "x": c.x, "y": c.y})

func _inside(c: Core) -> void:
	c.x = clampi(c.x, x0 + CR, x1 - CR)
	c.y = clampi(c.y, y0 + CR, y1 - CR)

func _drag(c: Core, p: Player) -> void:          # тёмное ядро волочится следом
	c.heat = 0
	var dx := c.x - p.x
	var dy := c.y - p.y
	var d := root(dx * dx + dy * dy)
	if d > 7200:
		c.x = p.x + dx * 7200 / d
		c.y = p.y + dy * 7200 / d
	_inside(c)

## Дуга. У стены и колонны цепь укорачивается, поэтому ядро никогда не застревает.
func _orbit(c: Core, p: Player) -> void:
	var ox := c.x
	var oy := c.y
	var w: int = mix(rules.spin, c.heat) * N / (360 * TPS)
	c.ang = (c.ang + c.dir * w) & (N - 1)
	c.spun += 1
	c.heat = mini(FULL, c.heat + int(rules.heat) * int(rules.heat_up[p.up[HEAT]]) * (2 if final() else 1) / 100)
	var want: int = mix(rules.radius, c.heat) + int(rules.grow) * p.up[CHAIN]
	c.r = mini(want, c.r + 1100) if c.r < want else maxi(want, c.r - 1100)
	for n in 24:
		var i := _wall(p.x + co(c.ang) * c.r / ONE, p.y + si(c.ang) * c.r / ONE, p)
		if i == -1:
			break
		if i >= 0 and _smash(i, c, p):
			continue
		c.r = maxi(0, c.r - 900)
		if c.r == 0:
			break
	c.x = p.x + co(c.ang) * c.r / ONE
	c.y = p.y + si(c.ang) * c.r / ONE
	c.vx = c.x - ox
	c.vy = c.y - oy
	if c.heat >= FULL:
		c.over += 1
		if c.over > rules.over:
			_throw(p, true)

## Что мешает ядру в этой точке: -1 ничего, -2 борт, иначе клетка (ближайшая к бойцу).
func _wall(x: int, y: int, p: Player) -> int:
	if x < x0 + CR or x > x1 - CR or y < y0 + CR or y > y1 - CR:
		return -2
	const R := CR - 400
	var out := -1
	var best := 1 << 40
	for cy in range((y - R) / U, (y + R) / U + 1):
		for cx in range((x - R) / U, (x + R) / U + 1):
			if at(cx, cy) == FREE:
				continue
			var m := mid(cy * W + cx)
			var d := (m.x - p.x) * (m.x - p.x) + (m.y - p.y) * (m.y - p.y)
			if d < best:
				best = d
				out = cy * W + cx
	return out

## Удар ядра по клетке. true - ящик разлетелся, путь свободен.
func _smash(i: int, c: Core, p: Player) -> bool:
	var m := mid(i)
	match cells[i]:
		CRATE, CRACK:
			if c.state == BACK:                          # рывок добивает только треснувшие
				if cells[i] == CRACK: _break(i, p.id)
				return true
			if c.heat >= _cost(i):
				c.heat -= _cost(i)
				_break(i, p.id)
				return true
			if tick - hurt.get(i, -99) > 30:             # холодное только скребёт
				events.append({"e": "scrape", "x": c.x, "y": c.y, "c": c.id})
			hurt[i] = tick
		BOILER: _light(i, rules.fuse, p.id)
	return false

func _break(i: int, by: int) -> void:
	var m := mid(i)
	events.append({"e": "break", "p": by, "x": m.x, "y": m.y, "loot": loot.get(i, -1)})
	_clear(i)
	if by >= 0: players[by].crates += 1
	if loot.has(i):
		items.append({"x": m.x, "y": m.y, "kind": loot[i], "t": 0})
		loot.erase(i)

func _light(i: int, fuse: int, by: int) -> void:
	if cells[i] != BOILER:
		return
	cells[i] = LIT
	lit[i] = {"t": fuse, "by": by}
	changed += 1
	var m := mid(i)
	events.append({"e": "lit", "p": by, "x": m.x, "y": m.y})

func _fly(c: Core) -> void:
	var p := players[c.by]
	var v := per(mix(rules.fly, c.heat))
	var a := angle(c.vx, c.vy)
	var d := mini(v, c.left)
	var dx := co(a) * d / ONE
	var dy := si(a) * d / ONE
	c.left -= d
	for n in 6:
		var h := cast(c.x, c.y, dx, dy)
		if h.x > T1:
			c.x += dx
			c.y += dy
			break
		c.x += dx * h.x / T1
		c.y += dy * h.x / T1
		dx -= dx * h.x / T1
		dy -= dy * h.x / T1
		if h.z >= 0 and (cells[h.z] == CRATE or cells[h.z] == CRACK):
			var cost := _cost(h.z)
			if c.heat >= cost:
				c.heat -= cost
				c.broke += 1
				_break(h.z, c.by)
				continue
			if cells[h.z] == CRACK: _break(h.z, c.by)
			else:
				cells[h.z] = CRACK
				changed += 1
				var m := mid(h.z)
				events.append({"e": "crack", "x": m.x, "y": m.y})
			_land(c)
			return
		if h.z >= 0: _light(h.z, rules.fuse, c.by)
		c.bounces += 1
		if c.bounces > rules.bounces:
			_land(c)
			return
		c.heat = maxi(0, c.heat - 150)
		if h.y == 0:
			dx = -dx
			c.vx = -c.vx
		else:
			dy = -dy
			c.vy = -c.vy
		events.append({"e": "bounce", "c": c.id, "x": c.x, "y": c.y, "heat": c.heat})
	if c.left <= 0 and c.state == FLY:
		_land(c)

func _land(c: Core) -> void:
	events.append({"e": "land", "c": c.id, "x": c.x, "y": c.y, "heat": c.heat})
	if c.by != c.id:                               # перехваченное после броска ждёт хозяина
		_loose(c, 0, 0, 90)
	else:
		c.state = LIE
		c.vx = 0
		c.vy = 0

func _loose(c: Core, vx: int, vy: int, t: int) -> void:
	if c.state == SPIN and players[c.by].core == c.id:
		players[c.by].core = -1
	c.state = LOOSE
	c.by = c.id
	c.heat = 0
	c.vx = vx
	c.vy = vy
	c.forge = t

func _slide(c: Core) -> void:
	var h := cast(c.x, c.y, c.vx, c.vy)
	if h.x > T1:
		c.x += c.vx
		c.y += c.vy
	elif h.y == 0: c.vx = -c.vx
	else: c.vy = -c.vy
	_inside(c)

## Рывок цепи: ядро мчит к хозяину напрямик, перелетает колонны, крушит ящики и бьёт со спины.
func _return(c: Core, p: Player) -> void:
	var dx := p.x - c.x
	var dy := p.y - c.y
	var d := maxi(1, root(dx * dx + dy * dy))
	var v := per(rules.back)
	c.vx = dx * v / d
	c.vy = dy * v / d
	if d < 7500 + v:
		if p.down and p.core < 0:                      # держишь - сразу на дугу, уже тёплым
			c.heat = rules.carry_heat
			_tie(p, c)
			c.spun = rules.poke
			events.append({"e": "spin", "p": p.id, "x": c.x, "y": c.y})
		else:
			c.state = HOME
			events.append({"e": "home", "p": p.id, "x": c.x, "y": c.y})
		return
	c.x += c.vx
	c.y += c.vy
	var i := cell(c.x, c.y)
	if cells[i] != FREE:
		_smash(i, c, p)

## Ядро в ядро: горячее срывает холодное с цепи, равные отскакивают.
func _clash() -> void:
	for i in PLAYERS:
		for j in range(i + 1, PLAYERS):
			var a := cores[i]
			var b := cores[j]
			if not a.live() or not b.live() or a.by == b.by or a.cd > 0 or b.cd > 0:
				continue
			var dx := b.x - a.x
			var dy := b.y - a.y
			if dx * dx + dy * dy >= (2 * CR + 700) * (2 * CR + 700):
				continue
			a.cd = 26
			b.cd = 26
			var d := maxi(1, root(dx * dx + dy * dy))
			var x := (a.x + b.x) / 2
			var y := (a.y + b.y) / 2
			if absi(a.heat - b.heat) < rules.margin:
				events.append({"e": "clash", "x": x, "y": y, "heat": maxi(a.heat, b.heat), "p": a.by, "q": b.by})
				for c: Core in [a, b]:
					c.heat = maxi(0, c.heat - 150)
					if c.state == SPIN:
						c.dir = -c.dir
						var p := players[c.by]
						var s := -1 if c == a else 1
						p.kx = s * dx * per(900) / d
						p.ky = s * dy * per(900) / d
					elif c.state == FLY: _land(c)
				continue
			var top := a if a.heat > b.heat else b
			var low := b if top == a else a
			var s := 1 if top == a else -1
			events.append({"e": "snap", "x": x, "y": y, "p": top.by, "q": low.by, "heat": top.heat})
			players[top.by].snaps += 1
			top.heat = maxi(0, top.heat - low.heat / 2 - 200)
			_loose(low, s * dx * per(1500) / d, s * dy * per(1500) / d, rules.forge)

func _touch(c: Core) -> void:
	for n in PLAYERS:
		if not c.live():
			return
		var p := players[ORDER[tick % 24][n]]
		if not p.alive or p.id == c.by or p.safe > 0 or not near(p, c.x, c.y, CR + PR):
			continue
		if c.state == SPIN and c.heat < rules.warm:      # холодная дуга не ранит, как и не ломает ящик
			continue
		if c.state == BACK:
			if c.hurt.has(p.id): continue
			c.hurt.append(p.id)
		var how := {SPIN: "spin", FLY: "fly", BACK: "back"}[c.state] as String
		var heat := c.heat
		if c.state == BACK: players[c.by].backs += 1
		elif c.state == SPIN: c.heat = 0
		var v := maxi(1, root(c.vx * c.vx + c.vy * c.vy))
		_hit(p, c.by, power(heat) if c.state == FLY or heat >= rules.white else 1 + int(final()), how, heat, c.vx * 1000 / v, c.vy * 1000 / v, c.x, c.y, c.bounces, c.broke)
		if c.state == FLY: _land(c)

func _hit(p: Player, by: int, dmg: int, how: String, heat: int, dx: int, dy: int, x: int, y: int, bank := 0, broke := 0) -> void:
	p.safe = rules.safe
	if by >= 0 and by != p.id and how != "blast": players[by].hits += 1
	if how == "blast" and by >= 0 and by != p.id: players[by].blasts += 1
	if p.shield:                                   # щит держит один любой удар
		p.shield = false
		events.append({"e": "block", "p": p.id, "by": by, "x": p.x, "y": p.y, "heat": heat})
		return
	dmg = mini(dmg, p.hp)
	p.hp -= dmg
	var k := per(500 + 140 * mini(dmg, 3))
	p.kx = dx * k / 1000
	p.ky = dy * k / 1000
	if p.core >= 0:                               # удар гасит раскрутку
		var c := cores[p.core]
		p.core = -1
		if c.id == p.id:
			c.state = HOME
			c.heat = 0
		else: _loose(c, 0, 0, 60)
	events.append({"e": "hit", "p": p.id, "by": by, "dmg": dmg, "how": how, "heat": heat, "x": x, "y": y, "dx": dx, "dy": dy, "bank": bank, "broke": broke, "kill": p.hp <= 0})
	if p.hp > 0:
		return
	p.alive = false
	p.place = 1 + players.filter(func(q): return q.alive).size()
	if by >= 0 and by != p.id: players[by].kills += 1
	events.append({"e": "out", "p": p.id, "by": by, "x": p.x, "y": p.y})
	var kinds := []                                # выбитый рассыпает часть усилений
	for u in 3:
		if p.up[u] > 0: kinds.append(u)
	var spots := []
	for r in 3:
		for cy in range(p.y / U - r, p.y / U + r + 1):
			for cx in range(p.x / U - r, p.x / U + r + 1):
				var v := Vector2i(cx, cy)
				if maxi(absi(cx - p.x / U), absi(cy - p.y / U)) == r and empty(cx, cy): spots.append(v)
	for i in mini(kinds.size(), spots.size()):
		items.append({"x": spots[i].x * U + U / 2, "y": spots[i].y * U + U / 2, "kind": kinds[i], "t": 0})

# ---------- котлы ----------
## Клетки, которые накроет взрыв. Их же картинка подсвечивает заранее.
func cross(i: int) -> Array:
	var out := [i]
	var v := Vector2i(i % W, i / W)
	for d in DIRS:
		for k in range(1, int(rules.blast) + 1):
			var q: Vector2i = v + d * k
			var m := q * U + Vector2i(U / 2, U / 2)
			if at(q.x, q.y) == PILLAR or m.x < x0 or m.x > x1 or m.y < y0 or m.y > y1:
				break
			out.append(q.y * W + q.x)
			if at(q.x, q.y) != FREE:
				break
	return out

func _boil() -> void:
	for i: int in lit.keys():
		var b: Dictionary = lit[i]
		b.t -= 1
		if b.t > 0:
			continue
		var zone := cross(i)
		var m := mid(i)
		_clear(i)
		events.append({"e": "blast", "p": b.by, "x": m.x, "y": m.y, "cells": zone})
		for q: int in zone:
			if cells[q] == CRATE or cells[q] == CRACK: _break(q, b.by)
			elif cells[q] == BOILER: _light(q, rules.chain_fuse, b.by)
		blasts.append({"cells": zone, "t": 0, "by": b.by, "c": i})
	for b: Dictionary in blasts:
		b.t += 1
		var m := mid(b.c)
		for n in PLAYERS:
			var p := players[ORDER[tick % 24][n]]
			if not p.alive or p.safe > 0:
				continue
			for q: int in b.cells:
				var v := mid(q)
				if absi(p.x - v.x) < 6000 and absi(p.y - v.y) < 6000:
					var dx := p.x - m.x
					var dy := p.y - m.y
					var d := maxi(1, root(dx * dx + dy * dy))
					_hit(p, b.by, int(rules.blast_dmg) + (1 if final() else 0), "blast", 2000, dx * 1000 / d, dy * 1000 / d, p.x, p.y)
					break
		items = items.filter(func(it): return it.kind != SKULL or not b.cells.has(cell(it.x, it.y)))
	blasts = blasts.filter(func(b): return b.t < 14)

# ---------- усиления и подвоз ----------
func wants(p: Player, kind: int) -> bool:
	if kind == SHIELD: return not p.shield
	if kind == PLATE: return p.hp < rules.hp
	return kind == SKULL or p.up[kind] < 3

func _items() -> void:
	for it: Dictionary in items.duplicate():
		it.t += 1
		if it.kind == SKULL and it.t > 900:
			items.erase(it)
			continue
		for n in PLAYERS:
			var p := players[ORDER[tick % 24][n]]
			if not p.alive or not near(p, it.x, it.y, 6200) or not wants(p, it.kind):
				continue
			items.erase(it)
			if it.kind == SKULL:
				_curse(p, curses % 2, -1)
				curses += 1
				break
			if it.kind == SHIELD: p.shield = true
			elif it.kind == PLATE: p.hp += 1
			else: p.up[it.kind] += 1
			events.append({"e": "pick", "p": p.id, "kind": it.kind, "x": it.x, "y": it.y})
			break

## Чтобы арена не пустела: сверху опускаются ящики и котлы, на четыре отражённых места сразу.
func _supply() -> void:
	if rules.blocks and tick >= rules.supply[0] and (tick - rules.supply[0]) % int(rules.supply[1]) == 0:
		for kind: int in [CRATE, CRATE, BOILER if supplies % 2 else CRATE]:
			for n in 40:
				var v := Vector2i(roll(8), roll(5))
				var m := v * U + Vector2i(U / 2, U / 2)
				if m.x < x0 + 2 * U or m.y < y0 + U:       # не под сходящийся борт
					if phase < PRESS.size() - 1 or m.x < x0 or m.y < y0: continue
				var all := mirrors(v)
				if not all.all(func(q): return empty(q.x, q.y) and not drops.any(func(e): return e.c == q.y * W + q.x)):
					continue
				var full := drops.any(func(e): return e.t == DROP)   # с начинкой только первая четвёрка
				var what := [HEAT, PLATE, CHAIN, -1, SPEED, PLATE][supplies % 6] as int
				for q: Vector2i in all:
					drops.append({"c": q.y * W + q.x, "kind": kind, "loot": what if kind == CRATE and not full and rules.items else -1, "t": DROP})
				break
		supplies += 1
		events.append({"e": "supply"})
	for e: Dictionary in drops.duplicate():
		e.t -= 1
		if e.t > 0:
			continue
		var m := mid(e.c)
		var busy := cells[e.c] != FREE or m.x < x0 or m.x > x1 or m.y < y0 or m.y > y1
		var taken := players.any(func(p): return p.alive and absi(p.x - m.x) < U / 2 + BR and absi(p.y - m.y) < U / 2 + BR)
		if taken and not busy and e.t > -120:            # на голову не падает: ждёт, пока отойдут
			continue
		drops.erase(e)
		if busy or taken:
			continue
		cells[e.c] = e.kind
		if e.loot >= 0: loot[e.c] = e.loot
		changed += 1
		items = items.filter(func(it): return cell(it.x, it.y) != e.c)
		events.append({"e": "dropped", "x": m.x, "y": m.y, "kind": e.kind})

func _end() -> void:
	for p in players:                              # ядро выбитого гаснет
		var c := cores[p.id]
		if not p.alive and c.by == p.id and c.state != LOOSE and c.state != LIE:
			c.state = LIE
			c.heat = 0
			c.vx = 0
			c.vy = 0
	var left := players.filter(func(p): return p.alive)
	if left.size() > 1 and tick < rules.limit * TPS:
		return
	over = true
	if left.size() > 1:                           # время вышло: у кого больше здоровья
		left.sort_custom(func(a, b): return a.hp > b.hp or (a.hp == b.hp and a.kills > b.kills))
		if left[0].hp == left[1].hp and left[0].kills == left[1].kills:
			left = []
	if not left.is_empty():
		winner = left[0].id
		left[0].place = 1
	events.append({"e": "end", "winner": winner})
