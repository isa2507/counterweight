class_name Weight
extends RefCounted
## Правила боя «Противовес»: лёгкое вращается вокруг тяжёлого.
## Без графики и случайности, только целые числа: одинаковый ввод даёт одинаковый матч.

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
const PR := 3700              # радиус бойца
const BOX := 4600             # половина колонны
const FULL := 3000            # накал: 1000 за полный виток
enum { RUN, HEAT, PLATE }     # усиления: ход, жар, пластина

## Всё, что подбираем на тестах. Скорости в сотых клетки в секунду, время в тиках.
const RULES := {
	"cores": 4,
	"hp": 6,                   # пять пластин и последний удар
	"walk": 340,
	"carry": 82,               # % скорости с ядром на привязи
	"reach": 27000,            # дальность захвата
	"spin": [170, 220],        # градусов в секунду: холодное и раскалённое
	"radius": [13500, 18500],  # радиус дуги: холодное и раскалённое
	"fly": [620, 1120],        # скорость полёта: холодное и раскалённое
	"drift": 240,              # тёмное ядро катится само
	"hot": 2000,               # с этого накала удар снимает две пластины
	"cool": 350,               # потеря накала на отскоке
	"bounces": 2,              # столько отскоков ядро остаётся опасным
	"over": 45,                # раскалённое до предела срывается через столько тиков
	"perfect": 5,              # точный захват: не раньше чем за столько тиков до ближней точки
	"bonus": 600,              # накал за точный захват
	"seal": 30,                # после захвата ядро нельзя украсть
	"buffer": 7,               # нажал чуть раньше - засчитается
	"miss": 22,                # пауза после промаха захватом
	"swing": 850,              # скорость облёта колонны
	"swing_wait": 50,
	"safe": 80,                # неуязвимость после удара
	"wave0": 8 * 60,
	"wave": 14 * 60,
	"run_up": [100, 106, 112], # % скорости по уровням
	"heat_up": [100, 118, 136],# % скорости накала по уровням
	"items": true,
	"press": [60, 75, 90, 105],   # секунды, когда борта сдвигаются
	"last": true,              # после последнего сдвига бортов любой удар двойной
	"limit": 180,
	"pillars": [45, 20, 105, 20, 45, 70, 105, 70],   # середины колонн, в десятых клетки
}
const PRESS := [Vector2i(0, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 2), Vector2i(4, 2)]
const ORDER := [[0, 1, 2, 3], [0, 1, 3, 2], [0, 2, 1, 3], [0, 2, 3, 1], [0, 3, 1, 2], [0, 3, 2, 1], [1, 0, 2, 3], [1, 0, 3, 2], [1, 2, 0, 3], [1, 2, 3, 0], [1, 3, 0, 2], [1, 3, 2, 0], [2, 0, 1, 3], [2, 0, 3, 1], [2, 1, 0, 3], [2, 1, 3, 0], [2, 3, 0, 1], [2, 3, 1, 0], [3, 0, 1, 2], [3, 0, 2, 1], [3, 1, 0, 2], [3, 1, 2, 0], [3, 2, 0, 1], [3, 2, 1, 0]]
const WARN := 3 * TPS
const MOVE := 60
const STARTS: Array[Vector2i] = [Vector2i(15000, 15000), Vector2i(135000, 75000), Vector2i(135000, 15000), Vector2i(15000, 75000)]
## Каждая волна: что лежит сверху и снизу, что слева и справа. Для всех четырёх углов картина одна.
const WAVES := [[RUN, HEAT], [PLATE, RUN], [HEAT, PLATE]]

class Player:
	var id := 0
	var x := 0
	var y := 0
	var vx := 0               # сдвиг за последний тик
	var vy := 0
	var face := 0
	var hp := 6
	var alive := true
	var down := false         # кнопка была нажата
	var buf := 0
	var lock := 0
	var core := -1
	var pillar := -1
	var pa := 0
	var pr := 0
	var pd := 1
	var pt := 0
	var rest := 0
	var kx := 0
	var ky := 0
	var safe := 0
	var up := [0, 0]
	var wave := -1
	var place := 0
	var kills := 0
	var throws := 0
	var hits := 0
	var steals := 0
	var perfects := 0
	var idle := 0             # тиков без ядра в досягаемости

class Core:
	var id := 0
	var x := 0
	var y := 0
	var vx := 0
	var vy := 0
	var heat := 0
	var live := false         # ранит всех, кроме owner
	var owner := -1
	var holder := -1
	var taut := false
	var prey := false         # схвачено живым у соперника
	var wait := 0
	var r := 0
	var ang := 0
	var dir := 1
	var over := 0
	var bounces := 0
	var seal := 0
	var turn := 0
	var stolen := false

var rules := RULES.duplicate(true)
var pillars: Array[Vector2i] = []
var tick := 0
var players: Array[Player] = []
var cores: Array[Core] = []
var items: Array = []          # {spot, kind, x, y}
var wave := -1
var x0 := 0
var y0 := 0
var x1 := W * U
var y1 := H * U
var phase := 0
var over := false
var winner := -1
var events: Array = []
static var SIN := PackedInt32Array()

static func _static_init() -> void:
	for i in N:
		SIN.append(roundi(sin(i * TAU / N) * ONE))

func _init(change := {}) -> void:
	for k in change:
		rules[k] = change[k]
	for i in range(0, rules.pillars.size(), 2):
		pillars.append(Vector2i(rules.pillars[i], rules.pillars[i + 1]) * (U / 10))
	for i in PLAYERS:
		var p := Player.new()
		p.id = i
		p.x = STARTS[i].x
		p.y = STARTS[i].y
		p.hp = rules.hp
		p.face = angle(W * U / 2 - p.x, H * U / 2 - p.y)
		players.append(p)
	var at: Array = {
		3: [Vector2i(75000, 45000), Vector2i(35000, 45000), Vector2i(115000, 45000)],
		4: [Vector2i(60000, 35000), Vector2i(90000, 55000), Vector2i(90000, 35000), Vector2i(60000, 55000)],   # по одному на каждого, до своего все бегут поровну
		5: [Vector2i(75000, 45000), Vector2i(30000, 45000), Vector2i(120000, 45000), Vector2i(75000, 15000), Vector2i(75000, 75000)],
		6: [Vector2i(60000, 45000), Vector2i(90000, 45000), Vector2i(20000, 45000), Vector2i(130000, 45000), Vector2i(75000, 15000), Vector2i(75000, 75000)],
	}[int(rules.cores)]
	for i in at.size():
		var c := Core.new()
		c.id = i
		c.x = at[i].x
		c.y = at[i].y
		cores.append(c)

# ---------- числа ----------
static func co(a: int) -> int: return SIN[(a + Q) & (N - 1)]
static func si(a: int) -> int: return SIN[a & (N - 1)]
static func root(v: int) -> int: return int(sqrt(float(v)))
static func per(v: int) -> int: return v * U / (100 * TPS)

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

func flight(heat: int) -> int:
	return per(mix(rules.fly, heat))

func open(x: int, y: int, r := CR) -> bool:
	if x < x0 + r or x > x1 - r or y < y0 + r or y > y1 - r:
		return false
	for b in pillars:
		if absi(x - b.x) < BOX + r and absi(y - b.y) < BOX + r:
			return false
	return true

## Первая преграда на отрезке: [доля пути, ось] или [T1 + 1, -1].
func cast(x: int, y: int, dx: int, dy: int) -> Vector2i:
	var best := T1 + 1
	var axis := -1
	if dx != 0:
		var t := ((x1 - CR if dx > 0 else x0 + CR) - x) * T1 / dx
		if t >= 0 and t < best:
			best = t
			axis = 0
	if dy != 0:
		var t := ((y1 - CR if dy > 0 else y0 + CR) - y) * T1 / dy
		if t >= 0 and t < best:
			best = t
			axis = 1
	const E := BOX + CR
	for b in pillars:
		var ax := -T1 * 100
		var bx := T1 * 100
		var ay := ax
		var by := bx
		if dx != 0:
			ax = (b.x + (-E if dx > 0 else E) - x) * T1 / dx
			bx = (b.x + (E if dx > 0 else -E) - x) * T1 / dx
		elif absi(x - b.x) >= E:
			continue
		if dy != 0:
			ay = (b.y + (-E if dy > 0 else E) - y) * T1 / dy
			by = (b.y + (E if dy > 0 else -E) - y) * T1 / dy
		elif absi(y - b.y) >= E:
			continue
		var inn := maxi(ax, ay)
		if inn >= 0 and inn < mini(bx, by) and inn < best:
			best = inn
			axis = 0 if ax > ay else 1
	return Vector2i(best, axis)

## Куда полетит ядро: точки ломаной. Тем же расчётом летит и само ядро.
func line(x: int, y: int, a: int, length: int, bounces: int) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(x, y)])
	var dx := co(a) * length / ONE
	var dy := si(a) * length / ONE
	for i in bounces + 1:
		var hit := cast(x, y, dx, dy)
		if hit.x > T1:
			out.append(Vector2(x + dx, y + dy))
			break
		x += dx * hit.x / T1
		y += dy * hit.x / T1
		dx -= dx * hit.x / T1
		dy -= dy * hit.x / T1
		if hit.y == 0: dx = -dx
		else: dy = -dy
		out.append(Vector2(x, y))
	return out

func tangent(c: Core) -> int:
	return (c.ang + c.dir * Q) & (N - 1)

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
		_touch(c)
	if rules.items:
		_items()
	for p in players:
		if p.alive:
			p.idle = 0 if p.core >= 0 or cores.any(func(c): return c.holder < 0 and near(p, c.x, c.y, rules.reach)) else p.idle + 1
	_end()

## Борта сошлись до конца: теперь каждый удар снимает две пластины, бой не затянется.
func final() -> bool:
	return rules.last and phase == PRESS.size() - 1

func near(p: Player, x: int, y: int, d: int) -> bool:
	return (p.x - x) * (p.x - x) + (p.y - y) * (p.y - y) < d * d

func _press() -> void:
	if phase < PRESS.size() - 1:
		var at: int = int(rules.press[phase]) * TPS
		if tick == at - WARN:
			events.append({"e": "warn", "n": phase + 1})
		if tick > at:
			var k := mini(tick - at, MOVE)
			var a: Vector2i = PRESS[phase]
			var b: Vector2i = PRESS[phase + 1]
			x0 = a.x * U + (b.x - a.x) * U * k / MOVE
			y0 = a.y * U + (b.y - a.y) * U * k / MOVE
			x1 = W * U - x0
			y1 = H * U - y0
			if k == MOVE:
				phase += 1
				events.append({"e": "press"})

## Что схватит кнопка прямо сейчас: номер ядра, 100 + номер колонны или -1.
func target(p: Player) -> int:
	var best := -1
	var top := 1 << 40
	for c in cores:
		if c.seal > 0 or c.holder == p.id:
			continue
		var d := root((p.x - c.x) * (p.x - c.x) + (p.y - c.y) * (p.y - c.y))
		if d < rules.reach:
			if c.live and c.owner != p.id:
				d -= 6000
			if d < top:
				top = d
				best = c.id
	if p.rest == 0:
		for i in pillars.size():
			var b := pillars[i]
			var d := root((p.x - b.x) * (p.x - b.x) + (p.y - b.y) * (p.y - b.y))
			if d < 24000 and d + 9000 < top:
				top = d + 9000
				best = 100 + i
	return best

func _player(p: Player, inp: Vector3i) -> void:
	p.safe = maxi(0, p.safe - 1)
	p.lock = maxi(0, p.lock - 1)
	p.rest = maxi(0, p.rest - 1)
	var held := inp.z > 0
	if held and not p.down and p.lock == 0:
		p.buf = rules.buffer
	p.down = held
	if p.buf > 0 and p.core < 0 and p.pillar < 0:
		var t := target(p)
		if t >= 0:
			p.buf = 0
			if t < 100: _grab(p, cores[t])
			else: _hook(p, t - 100)
		else:
			p.buf -= 1
			if p.buf == 0:
				p.lock = rules.miss
				events.append({"e": "miss", "p": p.id})
	if not held and p.buf == 0:
		if p.core >= 0 and cores[p.core].taut:
			_throw(p, false)
		elif p.core >= 0:                         # отпустил раньше, чем привязь натянулась
			cores[p.core].holder = -1
			p.core = -1
		if p.pillar >= 0:
			_unhook(p, true)
	var ox := p.x
	var oy := p.y
	if p.pillar >= 0:
		_swing(p)
	else:
		var sx := clampi(inp.x, -100, 100)
		var sy := clampi(inp.y, -100, 100)
		var l := root(sx * sx + sy * sy)
		if l > 100:
			sx = sx * 100 / l
			sy = sy * 100 / l
		var v: int = per(rules.walk) * rules.run_up[p.up[RUN]] / 100
		if p.core >= 0:
			v = v * rules.carry / 100
		_move(p, sx * v / 100 + p.kx, sy * v / 100 + p.ky)
		p.kx = p.kx * 90 / 100
		p.ky = p.ky * 90 / 100
		if l > 20:
			p.face = angle(sx, sy)
	if p.core >= 0:
		p.face = angle(cores[p.core].x - p.x, cores[p.core].y - p.y)
	p.vx = p.x - ox
	p.vy = p.y - oy

func _move(p: Player, dx: int, dy: int) -> bool:
	p.x += dx
	p.y += dy
	var ax := p.x
	var ay := p.y
	p.x = clampi(p.x, x0 + PR, x1 - PR)
	p.y = clampi(p.y, y0 + PR, y1 - PR)
	const E := BOX + PR - 400
	for b in pillars:
		var ox := p.x - b.x
		var oy := p.y - b.y
		if absi(ox) < E and absi(oy) < E:
			if absi(ox) > absi(oy): p.x = b.x + (E if ox > 0 else -E)
			else: p.y = b.y + (E if oy > 0 else -E)
	return p.x != ax or p.y != ay

func _apart() -> void:
	for i in PLAYERS:
		for j in range(i + 1, PLAYERS):
			var a := players[i]
			var b := players[j]
			if not a.alive or not b.alive or not near(a, b.x, b.y, 2 * PR):
				continue
			var dx := b.x - a.x
			var dy := b.y - a.y
			var d := maxi(1, root(dx * dx + dy * dy))
			var k := (2 * PR - d) / 2 + 1
			_move(a, -dx * k / d, -dy * k / d)
			_move(b, dx * k / d, dy * k / d)

# ---------- захват ----------
func _grab(p: Player, c: Core) -> void:
	if c.holder >= 0:
		var q := players[c.holder]
		q.core = -1
		c.stolen = true
		p.steals += 1
		events.append({"e": "steal", "p": p.id, "q": q.id, "x": c.x, "y": c.y})
	else:
		c.stolen = false
		events.append({"e": "grab", "p": p.id, "x": c.x, "y": c.y, "live": c.live})
	c.prey = c.live and c.owner != p.id
	c.holder = p.id
	c.taut = false
	c.wait = 0
	c.seal = rules.seal
	p.core = c.id
	if not c.live:
		_tie(p, c)

## Привязь натянулась: ядро идёт по дуге. Сохраняется только скорость поперёк привязи.
func _tie(p: Player, c: Core) -> void:
	var dx := c.x - p.x
	var dy := c.y - p.y
	var d := maxi(1, root(dx * dx + dy * dy))
	var v := maxi(1, root(c.vx * c.vx + c.vy * c.vy))
	var cross := dx * c.vy - dy * c.vx
	var side := cross
	if absi(cross) < d * 60:                      # ядро стоит: сторону задаёт ход бойца, иначе центр поля
		side = dy * p.vx - dx * p.vy
	if side == 0:
		side = dx * (H * U / 2 - p.y) - dy * (W * U / 2 - p.x)
	c.dir = 1 if side >= 0 else -1
	c.ang = angle(dx, dy)
	c.r = d
	var part := mini(1000, absi(cross) * 1000 / (d * v))
	c.heat = c.heat * part / 1000 if c.live else 0
	if c.prey and not c.stolen and c.wait <= rules.perfect and part > 940:   # чужой бросок пойман на лету вовремя
		c.heat = mini(FULL, c.heat + int(rules.bonus))
		p.perfects += 1
		events.append({"e": "perfect", "p": p.id, "x": c.x, "y": c.y})
	c.taut = true
	c.live = true
	c.owner = p.id
	c.over = 0
	c.turn = 0
	c.bounces = 0

func _throw(p: Player, slip: bool) -> void:
	var c := cores[p.core]
	var a := tangent(c)
	var v := flight(c.heat)
	c.vx = co(a) * v / ONE
	c.vy = si(a) * v / ONE
	c.holder = -1
	c.taut = false
	c.bounces = 0
	c.seal = 6
	p.core = -1
	p.throws += 1
	events.append({"e": "throw", "p": p.id, "c": c.id, "x": c.x, "y": c.y, "a": a, "heat": c.heat, "slip": slip})

func _dark(c: Core) -> void:
	c.live = false
	c.heat = 0
	if c.holder >= 0:
		players[c.holder].core = -1
		c.holder = -1
	c.taut = false

func _hook(p: Player, i: int) -> void:
	var b := pillars[i]
	var dx := p.x - b.x
	var dy := p.y - b.y
	var mx := p.vx
	var my := p.vy
	if mx == 0 and my == 0:
		mx = co(p.face)
		my = si(p.face)
	p.pillar = i
	p.pa = angle(dx, dy)
	p.pr = maxi(root(dx * dx + dy * dy), 11500)
	p.pd = 1 if dx * my - dy * mx >= 0 else -1
	p.pt = 0
	events.append({"e": "hook", "p": p.id, "i": i})

func _swing(p: Player) -> void:
	var b := pillars[p.pillar]
	var w: int = maxi(1, per(rules.swing) * 652 / p.pr)     # 652 = N / 2пи
	p.pa = (p.pa + p.pd * w) & (N - 1)
	p.pt += w
	p.face = (p.pa + p.pd * Q) & (N - 1)
	var stuck := _move(p, b.x + co(p.pa) * p.pr / ONE - p.x, b.y + si(p.pa) * p.pr / ONE - p.y)
	if stuck or p.pt > N:
		_unhook(p, not stuck)

func _unhook(p: Player, fling: bool) -> void:
	if fling:
		var v := per(rules.swing)
		p.kx = co(p.pa + p.pd * Q) * v / ONE
		p.ky = si(p.pa + p.pd * Q) * v / ONE
	p.pillar = -1
	p.rest = rules.swing_wait
	events.append({"e": "unhook", "p": p.id})

# ---------- ядра ----------
func _core(c: Core) -> void:
	c.seal = maxi(0, c.seal - 1)
	if c.holder >= 0 and c.taut:
		_orbit(c, players[c.holder])
		return
	_fly(c)
	if c.holder >= 0:
		var p := players[c.holder]
		c.wait += 1
		if (c.x - p.x) * c.vx + (c.y - p.y) * c.vy >= 0 or c.wait > 40:
			_tie(p, c)
	elif not c.live and (c.vx != 0 or c.vy != 0):   # остывает до спокойного хода и так и катится
		var v := root(c.vx * c.vx + c.vy * c.vy)
		var want := per(rules.drift)
		if v > want * 102 / 100: v = maxi(want, v * 96 / 100)
		elif v < want * 98 / 100: v = want
		else: return
		var a := angle(c.vx, c.vy)
		c.vx = co(a) * v / ONE
		c.vy = si(a) * v / ONE

func _fly(c: Core) -> void:
	var dx := c.vx
	var dy := c.vy
	for i in 3:
		var hit := cast(c.x, c.y, dx, dy)
		if hit.x > T1:
			c.x += dx
			c.y += dy
			break
		var mx := dx * hit.x / T1
		var my := dy * hit.x / T1
		c.x += mx
		c.y += my
		dx -= mx
		dy -= my
		if hit.y == 0:
			dx = -dx
			c.vx = -c.vx
		else:
			dy = -dy
			c.vy = -c.vy
		_bounce(c)
	c.x = clampi(c.x, x0 + CR, x1 - CR)
	c.y = clampi(c.y, y0 + CR, y1 - CR)

func _bounce(c: Core) -> void:
	events.append({"e": "bounce", "c": c.id, "x": c.x, "y": c.y, "live": c.live, "heat": c.heat})
	if not c.live:
		return
	c.bounces += 1
	if c.bounces > rules.bounces and c.holder < 0:
		_dark(c)
		events.append({"e": "cool", "c": c.id, "x": c.x, "y": c.y})
		return
	c.heat = maxi(0, c.heat - int(rules.cool))
	_speed(c, flight(c.heat))

func _speed(c: Core, v: int) -> void:
	var a := angle(c.vx, c.vy)
	c.vx = co(a) * v / ONE
	c.vy = si(a) * v / ONE

func _orbit(c: Core, p: Player) -> void:
	var ox := c.x
	var oy := c.y
	c.r += clampi(mix(rules.radius, c.heat) - c.r, -700, 700)
	var w: int = mix(rules.spin, c.heat) * N / (360 * TPS)
	var a := (c.ang + c.dir * w) & (N - 1)
	var x := p.x + co(a) * c.r / ONE
	var y := p.y + si(a) * c.r / ONE
	if open(x, y):
		c.ang = a
		c.x = x
		c.y = y
		c.turn += w
		c.heat = mini(FULL, c.heat + w * 1000 / N * rules.heat_up[p.up[HEAT]] / 100)
	else:                                        # задело преграду: отскочило назад и остыло
		c.dir = -c.dir
		c.heat = maxi(0, c.heat - 500)
		events.append({"e": "clank", "c": c.id, "x": c.x, "y": c.y})
		var ok := false
		for k in 14:
			x = p.x + co(c.ang) * c.r / ONE
			y = p.y + si(c.ang) * c.r / ONE
			if open(x, y):
				ok = true
				break
			c.r -= 700
			if c.r < 7500:
				break
		if not ok:                                 # совсем нет места: привязь лопнула
			c.x = clampi(c.x, x0 + CR, x1 - CR)
			c.y = clampi(c.y, y0 + CR, y1 - CR)
			c.vx = W * U / 2 - c.x
			c.vy = H * U / 2 - c.y
			_dark(c)
			_speed(c, per(rules.drift))
			return
		c.x = x
		c.y = y
	c.vx = c.x - ox
	c.vy = c.y - oy
	if c.heat >= FULL:
		c.over += 1
		if c.over > rules.over:
			_throw(p, true)

## Ядро в ядро: живое отдаёт ход тёмному, два живых разлетаются.
func _clash() -> void:
	for i in cores.size():
		for j in range(i + 1, cores.size()):
			var a := cores[i]
			var b := cores[j]
			var dx := b.x - a.x
			var dy := b.y - a.y
			var d2 := dx * dx + dy * dy
			if d2 >= 4 * CR * CR or d2 == 0:
				continue
			var rel := (b.vx - a.vx) * dx + (b.vy - a.vy) * dy
			if rel >= 0:
				continue
			var d := root(d2)
			var both := a.live and b.live
			events.append({"e": "clash", "x": (a.x + b.x) / 2, "y": (a.y + b.y) / 2, "both": both, "heat": maxi(a.heat, b.heat)})
			var gap := (2 * CR - d) / 2 + 20         # развести, чтобы не сталкивались повторно
			for q: Array in [[a, -1], [b, 1]]:
				var x: int = q[0].x + q[1] * dx * gap / d
				var y: int = q[0].y + q[1] * dy * gap / d
				if q[0].holder < 0 and open(x, y):
					q[0].x = x
					q[0].y = y
			var k := rel / d                         # встречная скорость вдоль линии удара
			for c: Core in [a, b]:
				if c.holder >= 0:                      # удар выбивает ядро с дуги
					players[c.holder].core = -1
					c.holder = -1
					c.taut = false
			a.vx += dx * k / d
			a.vy += dy * k / d
			b.vx -= dx * k / d
			b.vy -= dy * k / d
			if both:
				for c: Core in [a, b]:
					c.heat = maxi(0, c.heat - int(rules.cool))
					_speed(c, flight(c.heat))
			elif a.live or b.live:
				var hot := a if a.live else b
				var cold := b if a.live else a
				if cold.vx * cold.vx + cold.vy * cold.vy > hot.vx * hot.vx + hot.vy * hot.vy:
					cold.live = true                     # бильярд: ход ушёл дальше вместе с накалом
					cold.owner = hot.owner
					cold.heat = hot.heat
					cold.bounces = hot.bounces
					_speed(cold, flight(cold.heat))
					_dark(hot)
				else:
					_speed(hot, flight(hot.heat))

func _touch(c: Core) -> void:
	for n in PLAYERS:
		var p := players[ORDER[tick % 24][n]]
		if not p.alive or not near(p, c.x, c.y, CR + PR):
			continue
		if c.live:
			if c.owner != p.id and p.safe == 0:
				_hit(p, c)
				return
		elif c.holder < 0:                          # тёмное не ранит, просто отскакивает
			var dx := c.x - p.x
			var dy := c.y - p.y
			var d := maxi(1, root(dx * dx + dy * dy))
			var x := p.x + dx * (CR + PR) / d
			var y := p.y + dy * (CR + PR) / d
			if open(x, y):
				c.x = x
				c.y = y
			var dot := (c.vx * dx + c.vy * dy) / d
			if dot <= 0:
				c.vx -= 2 * dot * dx / d
				c.vy -= 2 * dot * dy / d
				c.vx += p.vx / 2 + dx * 40 / d
				c.vy += p.vy / 2 + dy * 40 / d

func _hit(p: Player, c: Core) -> void:
	var dmg := 2 if c.heat >= rules.hot or final() else 1
	var by := players[c.owner]
	var spin := c.holder >= 0 and c.taut
	var v := maxi(1, root(c.vx * c.vx + c.vy * c.vy))
	p.hp -= dmg
	p.safe = rules.safe
	p.kx = c.vx * per(520 + 160 * dmg) / v
	p.ky = c.vy * per(520 + 160 * dmg) / v
	by.hits += 1
	if p.core >= 0:                               # удар выбивает ядро из рук
		_dark(cores[p.core])
	if p.pillar >= 0:
		_unhook(p, false)
	events.append({"e": "hit", "p": p.id, "by": by.id, "dmg": dmg, "x": c.x, "y": c.y, "heat": c.heat, "spin": spin, "bank": c.bounces, "stolen": c.stolen, "dx": c.vx, "dy": c.vy})
	var dx := c.x - p.x
	var dy := c.y - p.y
	var d := maxi(1, root(dx * dx + dy * dy))
	var dot := (c.vx * dx + c.vy * dy) / d
	if dot < 0:
		c.vx -= 2 * dot * dx / d
		c.vy -= 2 * dot * dy / d
	_dark(c)
	if p.hp <= 0:
		p.alive = false
		p.place = 1 + players.filter(func(q): return q.alive).size()
		by.kills += 1
		events.append({"e": "out", "p": p.id, "by": by.id, "x": p.x, "y": p.y})

# ---------- усиления ----------
func next_wave() -> int:                        # тик следующей волны
	return rules.wave0 + (wave + 1) * int(rules.wave)

func _spot(i: int) -> Vector2i:
	return [Vector2i(75000, y0 + 15000), Vector2i(75000, y1 - 15000), Vector2i(x0 + 20000, 45000), Vector2i(x1 - 20000, 45000)][i]

func _items() -> void:
	if tick == next_wave():
		wave += 1
		items.clear()
		for i in 4:
			items.append({"spot": i, "kind": WAVES[wave % 3][i / 2]})
		events.append({"e": "wave", "n": wave})
	for it: Dictionary in items.duplicate():
		var at := _spot(it.spot)
		for n in PLAYERS:
			var p := players[ORDER[tick % 24][n]]
			if p.alive and p.wave < wave and near(p, at.x, at.y, 8500) and wants(p, it.kind):
				p.wave = wave                           # одно усиление в руки за волну
				if it.kind == PLATE: p.hp += 1
				else: p.up[it.kind] += 1
				items.erase(it)
				events.append({"e": "pick", "p": p.id, "kind": it.kind, "x": at.x, "y": at.y})
				break

func wants(p: Player, kind: int) -> bool:
	return p.hp < rules.hp if kind == PLATE else p.up[kind] < 2

func _end() -> void:
	var left := players.filter(func(p): return p.alive)
	if left.size() > 1 and tick < rules.limit * TPS:
		return
	over = true
	if left.size() > 1:                           # время вышло: у кого больше брони
		left.sort_custom(func(a, b): return a.hp > b.hp or (a.hp == b.hp and a.kills > b.kills))
		if left[0].hp == left[1].hp and left[0].kills == left[1].kills:
			left = []
	if not left.is_empty():
		winner = left[0].id
		left[0].place = 1
	events.append({"e": "end", "winner": winner})
