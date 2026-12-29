class_name Fight
extends RefCounted
## Проверка новой боевой системы. Правила прежней версии лежат в core/sim.gd и не тронуты.
## Без графики и случайности, только целые числа: одинаковый ввод даёт одинаковый матч.

const TPS := 30
const W := 11
const H := 9
const U := 1000               # единиц в одной клетке
const PLAYERS := 4
const ZAP_TTL := 4            # сколько тиков клетка бьёт током
const STUN := 21              # 0.7 с после удара о преграду
const CREDIT := 120           # 4 с выбивание засчитывается последнему толкнувшему
const CRUMBLE_START := 60 * TPS
const CRUMBLE_EVERY := 60
const CRUMBLE_WARN := 90
const FINAL_GROUPS := 5
const FINAL_HOLD := 12 * TPS

## Всё, что подбираем на тестах, собрано здесь.
const RULES := {
	"fuse": 57,                # 1.9 с до разряда
	"reach": 3,                # дальность волны в клетках: усилениями не меняется
	"wave": [3, 5, 6],         # на каком тике волна входит в 1-ю, 2-ю, 3-ю клетку: она разгоняется
	"throw": [5, 5, 3, 1],     # на сколько клеток бросает с самой катушки и с 1-й, 2-й, 3-й клетки
	"speed": [145, 157, 169],  # единиц за тик на каждом уровне: +8 % и +16 %
	"coils": [2, 3],
	"force": [0, 1],           # прибавка к броску в клетках
	"loot": [2, 1, 1],         # сколько в каждой четверти поля: скорость, катушка, сила
	"relay": true,             # передача импульса при столкновении в полёте
	"hold": false,             # вариант Б: держишь кнопку - катушка ждёт, отпустил - разряд
	"tap": 7,                  # отпустил раньше - обычная катушка с таймером
	"hold_min": 27,            # раньше 0.9 с после установки не сработает
	"hold_max": 90,            # дольше 3 с не удержать
	"release": 9,              # 0.3 с от отпускания до волны: последнее предупреждение
}

enum { FLOOR, WALL, VOID, CRATE }
enum { WALK, FLY, STUNNED, OUT }
enum { SPEED, COIL, FORCE }
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

# Левая верхняя четверть, остальное - зеркальные копии. # стена, x ящик, S старт
const ARENA := [
	"...x.x",
	".S...x",
	"..#x.#",
	"x.x..x",
	"x..#..",
]

class Player:
	var id := 0
	var x := 0
	var y := 0
	var state := WALK
	var face := 0             # индекс в DIRS
	var moving := false
	var t := 0                # тиков в текущем состоянии
	var dur := 0
	var fx := 0
	var fy := 0
	var tx := 0
	var ty := 0
	var dir := 0              # куда летит
	var slam := false         # полёт кончится ударом
	var chain := 0            # сколько раз подбросило без приземления
	var devices := 0
	var up := [0, 0, 0]       # уровни усилений: скорость, катушки, сила
	var last_by := -1
	var last_at := -100000
	var place := 0
	var kills := 0
	func cell() -> Vector2i:
		return Vector2i(floori((x + 500) / 1000.0), floori((y + 500) / 1000.0))

class Device:
	var id := 0
	var owner := 0
	var c := Vector2i.ZERO
	var fuse := 0
	var age := 0
	var held := false
	var force := 0

class Wave:
	var det := 0
	var owner := 0
	var force := 0
	var c := Vector2i.ZERO
	var d := 0
	var k := 0
	var t := 0

class Zap:
	var det := 0
	var owner := 0
	var force := 0
	var c := Vector2i.ZERO
	var d := -1
	var k := 0
	var ttl := ZAP_TTL

var rules: Dictionary
var layout: Array
var tick := 0
var next_crumble := CRUMBLE_START
var grid := PackedByteArray()
var loot := {}                # клетка с ящиком -> усиление внутри
var items := {}               # клетка -> усиление на полу
var players: Array[Player] = []
var devices: Array[Device] = []
var waves: Array[Wave] = []
var zaps: Array[Zap] = []
var hits := {}                # id разряда -> битовая маска уже задетых игроков
var warn := {}
var order: Array = []
var crumbled := 0
var next_id := 1
var over := false
var winner := -1
var events: Array = []

func _init(seed_value := 0, arena: Array = ARENA, change := {}) -> void:
	rules = RULES.duplicate(true)
	rules.merge(change, true)
	layout = arena
	grid.resize(W * H)
	var spawns: Array[Vector2i] = []
	for y in H:
		for x in W:
			var ch: String = layout[mini(y, H - 1 - y)][mini(x, W - 1 - x)]
			grid[y * W + x] = {"#": WALL, "o": VOID, "x": CRATE}.get(ch, FLOOR)
			if ch == "S":
				spawns.append(Vector2i(x, y))
	for i in PLAYERS:
		var p := Player.new()
		p.id = i
		p.x = spawns[i].x * U
		p.y = spawns[i].y * U
		p.face = 0 if spawns[i].x < W / 2 else 2
		players.append(p)
	_hide_loot(seed_value)
	_build_order()

## Содержимое ящиков зеркально: у каждого игрока в его четверти лежит одно и то же
## на одних и тех же местах. Удача одна на всех, разница - в том, кто быстрее и смелее.
func _hide_loot(seed_value: int) -> void:
	var spots: Array[Vector2i] = []
	for y in (H + 1) / 2:
		for x in (W + 1) / 2:
			if layout[y][x] == "x" and x != W / 2 and y != H / 2:
				spots.append(Vector2i(x, y))
	var r := seed_value * 7919 + 12345
	for i in range(spots.size() - 1, 0, -1):
		r = (r * 1103515245 + 12345) & 0x7fffffff
		var j := (r >> 8) % (i + 1)
		var s := spots[i]
		spots[i] = spots[j]
		spots[j] = s
	var n := 0
	for kind in 3:
		for i in rules.loot[kind]:
			if n < spots.size():
				var q := spots[n]
				n += 1
				for m in [q, Vector2i(W - 1 - q.x, q.y), Vector2i(q.x, H - 1 - q.y), Vector2i(W - 1 - q.x, H - 1 - q.y)]:
					loot[m] = kind

func _build_order() -> void:
	var groups := {}
	for y in H:
		for x in W:
			var key := Vector2i(mini(x, W - 1 - x), mini(y, H - 1 - y))
			if not groups.has(key):
				groups[key] = []
			groups[key].append(Vector2i(x, y))
	var keys := groups.keys()
	keys.sort_custom(func(a, b): return _order_key(a) < _order_key(b))
	for k in keys:
		if layout[k.y][k.x] != "o":
			order.append(groups[k])

func _order_key(q: Vector2i) -> int:
	var dx := W / 2 - q.x
	var dy := H / 2 - q.y
	return mini(q.x, q.y) * 100000 - (dx * dx + dy * dy) * 100 + q.x

# ---------- вопросы к полю ----------
func at(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= W or c.y >= H:
		return VOID
	return grid[c.y * W + c.x]

func solid(c: Vector2i) -> bool:
	return at(c) == WALL or at(c) == CRATE

func device_at(c: Vector2i) -> Device:
	for d in devices:
		if d.c == c:
			return d
	return null

func walkable(c: Vector2i) -> bool:
	return at(c) == FLOOR and device_at(c) == null

func coils(p: Player) -> int:
	return rules.coils[p.up[COIL]]

func pace(p: Player) -> int:
	return rules.speed[p.up[SPEED]]

func power(p: Player) -> int:
	return rules.force[p.up[FORCE]]

## Клетки, которые накроет волна в одну сторону. Ящик в списке последний: дальше не пройдёт.
func lane(origin: Vector2i, dir: int) -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	for k in range(1, rules.reach + 1):
		var c := origin + DIRS[dir] * k
		if at(c) == WALL or c.x < 0 or c.y < 0 or c.x >= W or c.y >= H:
			break
		res.append(c)
		if at(c) == CRATE:
			break
	return res

## Куда улетит игрок из клетки from при броске на n клеток.
func flight(from: Vector2i, dir: int, n: int) -> Dictionary:
	var c := from
	for i in n:
		var nc := c + DIRS[dir]
		if solid(nc):
			return {"land": c, "slam": true, "hit": nc, "lethal": at(c) == VOID}
		c = nc
		if c.x < -1 or c.y < -1 or c.x > W or c.y > H:       # уже далеко за краем
			break
	return {"land": c, "slam": false, "hit": c, "lethal": at(c) == VOID}

func throw_from(k: int, force: int) -> int:
	return rules.throw[k] + force

# ---------- ход ----------
## inputs[i] = Vector3i(стик_x, стик_y, кнопка), стик от -100 до 100.
## Кнопка: бит 1 - нажал в этом тике, бит 2 - держит.
func step(inputs: Array) -> void:
	events.clear()
	if over:
		return
	tick += 1
	_crumble()
	for n in PLAYERS:
		var p := players[(n + tick) % PLAYERS]      # приоритет чередуется
		var inp: Vector3i = inputs[p.id]
		p.t += 1
		match p.state:
			WALK:
				if inp.z & 1:
					_place(p)
				p.moving = _walk(p, clampi(inp.x, -100, 100), clampi(inp.y, -100, 100))
				_pick(p)
			STUNNED:
				if p.t >= STUN:
					_set_state(p, WALK)
			FLY:
				_fly(p)
	_devices(inputs)
	_waves()
	_falls()

func _set_state(p: Player, s: int) -> void:
	p.state = s
	p.t = 0
	p.moving = false

func _pick(p: Player) -> void:
	var c := p.cell()
	if items.has(c):
		var kind: int = items[c]
		items.erase(c)
		var top: int = [rules.speed, rules.coils, rules.force][kind].size() - 1
		var grew: bool = p.up[kind] < top
		p.up[kind] = mini(p.up[kind] + 1, top)
		events.append({"e": "pick", "p": p.id, "c": c, "kind": kind, "grew": grew})

func _place(p: Player) -> void:
	var c := p.cell()
	if p.devices >= coils(p) or at(c) != FLOOR or device_at(c) != null:
		return
	var d := Device.new()
	d.id = next_id
	next_id += 1
	d.owner = p.id
	d.c = c
	d.fuse = rules.fuse
	d.force = power(p)
	d.held = rules.hold
	devices.append(d)
	p.devices += 1
	events.append({"e": "place", "p": p.id, "c": c, "id": d.id})

func _walk(p: Player, sx: int, sy: int) -> bool:
	var ax := absi(sx)
	var ay := absi(sy)
	if maxi(ax, ay) < 25:
		return false
	var dx := 0 if sx > 0 else 2
	var dy := 1 if sy > 0 else 3
	var first := dx if ax >= ay else dy
	var second := dy if ax >= ay else dx
	if _go(p, first):
		return true
	if mini(ax, ay) >= 25 and _go(p, second):
		return true
	p.face = first
	return false

## Шаг вдоль линии клеток. Игрок всегда стоит на центре строки или столбца,
## поэтому повороты точные, а срезать угол помогает подтягивание к проходу.
func _go(p: Player, dir: int) -> bool:
	var d := DIRS[dir]
	var c := p.cell()
	var ox := p.x - c.x * U
	var oy := p.y - c.y * U
	var fwd := ox * d.x + oy * d.y
	var side := oy if d.x != 0 else ox
	var sdir := Vector2i(0, 1) if d.x != 0 else Vector2i(1, 0)
	var full := pace(p)
	var budget := full
	var open := walkable(c + d)
	if side != 0:
		if open:
			var m := mini(absi(side), budget)
			_shift(p, sdir, -signi(side) * m)
			budget -= m
		else:
			var nb := c + sdir * signi(side)
			if absi(side) >= 200 and walkable(nb) and walkable(nb + d):
				_shift(p, sdir, signi(side) * mini(budget, U - absi(side)))
				p.face = dir
				return true
			return false
		p.face = dir
		if budget <= 0 or absi(side) > full:
			return true
		fwd = 0
	if fwd < 0:
		var m2 := mini(-fwd, budget)
		_shift(p, d, m2)
		budget -= m2
		p.face = dir
		if not open or budget <= 0:
			return true
	if open:
		_shift(p, d, budget)
		p.face = dir
		return true
	return false

func _shift(p: Player, d: Vector2i, n: int) -> void:
	p.x += d.x * n
	p.y += d.y * n

# ---------- полёт ----------
func _throw(p: Player, dir: int, n: int, by: int, how: String, info := {}) -> void:
	var from := p.cell()
	var f := flight(from, dir, n)
	p.chain = p.chain + 1 if p.state == FLY else 1
	p.fx = p.x
	p.fy = p.y
	p.tx = f.land.x * U
	p.ty = f.land.y * U
	p.dir = dir
	p.face = dir
	p.slam = f.slam
	_set_state(p, FLY)
	var dist := absi(f.land.x - from.x) + absi(f.land.y - from.y)
	p.dur = 5 + dist * 2
	p.last_by = by
	p.last_at = tick
	var e := {"e": how, "p": p.id, "by": by, "d": dir, "n": n, "dist": dist, "from": from, "land": f.land, "slam": f.slam, "lethal": f.lethal, "chain": p.chain}
	e.merge(info)
	events.append(e)

func _fly(p: Player) -> void:
	var was := p.cell()
	# быстрый старт и торможение к концу: путь (2t - t^2)
	var a := p.t * (2 * p.dur - p.t)
	var b := p.dur * p.dur
	p.x = p.fx + (p.tx - p.fx) * a / b
	p.y = p.fy + (p.ty - p.fy) * a / b
	if rules.relay and p.cell() != was and _relay(p, was):
		return
	if p.t < p.dur:
		return
	if at(p.cell()) == VOID:
		_set_state(p, WALK)                         # упадёт в _falls
		return
	if p.slam:
		var c := p.cell() + DIRS[p.dir]
		if at(c) == CRATE:
			_break(c, p.last_by, p.dir)
		_set_state(p, STUNNED)
		events.append({"e": "slam", "p": p.id, "d": p.dir, "c": c})
	else:
		_set_state(p, WALK)
		events.append({"e": "land", "p": p.id})
	p.chain = 0

## Передача импульса: летящий врезается в игрока, останавливается перед ним,
## а тот улетает на остаток пути.
func _relay(p: Player, was: Vector2i) -> bool:
	var c := p.cell()
	var goal := Vector2i(p.tx / U, p.ty / U)
	for q in players:
		if q.id == p.id or q.state == OUT or q.state == FLY or q.cell() != c or at(c) == VOID:
			continue
		var left := maxi(1, absi(goal.x - c.x) + absi(goal.y - c.y) + (1 if p.slam else 0))
		var by := p.last_by
		var d := p.dir
		p.x = was.x * U
		p.y = was.y * U
		_set_state(p, WALK)
		p.chain = 0
		_throw(q, d, left, by, "relay", {"src": p.id})
		return true
	return false

# ---------- катушки и волны ----------
func _devices(inputs: Array) -> void:
	for d: Device in devices.duplicate():
		d.age += 1
		if d.held:
			var p := players[d.owner]
			if d.age < rules.hold_max and inputs[d.owner].z & 2 and p.state == WALK:
				continue
			d.held = false                          # отпустил, вышло время или сбили
			if d.age >= rules.tap:
				d.fuse = maxi(rules.release, rules.hold_min - d.age)
				events.append({"e": "release", "p": d.owner, "id": d.id})
		d.fuse -= 1
		if d.fuse <= 0 and devices.has(d):
			_detonate(d, false)

func _detonate(d: Device, chained: bool) -> void:
	devices.erase(d)
	players[d.owner].devices -= 1
	hits[d.id] = 0
	events.append({"e": "boom", "p": d.owner, "c": d.c, "id": d.id, "chained": chained, "force": d.force})
	_zap(d.id, d.owner, d.force, d.c, -1, 0)
	for i in 4:
		var w := Wave.new()
		w.det = d.id
		w.owner = d.owner
		w.force = d.force
		w.c = d.c
		w.d = i
		waves.append(w)

func _zap(det: int, owner: int, force: int, c: Vector2i, dir: int, k: int) -> void:
	var z := Zap.new()
	z.det = det
	z.owner = owner
	z.force = force
	z.c = c
	z.d = dir
	z.k = k
	zaps.append(z)
	events.append({"e": "zap", "p": owner, "c": c, "d": dir, "k": k})

func _waves() -> void:
	var live: Array[Wave] = []
	for w: Wave in waves.duplicate():
		w.t += 1
		if w.t >= rules.wave[w.k]:
			w.k += 1
			var c := w.c + DIRS[w.d] * w.k
			if at(c) == WALL:
				events.append({"e": "block", "c": c, "d": w.d})
				continue
			if at(c) == CRATE:
				_break(c, w.owner, w.d)
				continue
			_zap(w.det, w.owner, w.force, c, w.d, w.k)
			var next := device_at(c)
			if next != null:
				var before := waves.size()
				_detonate(next, true)
				for i in range(before, waves.size()):
					live.append(waves[i])
			if w.k >= rules.reach:
				continue
		live.append(w)
	waves = live
	for z in zaps:
		for p in players:
			if p.state != OUT and p.cell() == z.c and not (hits[z.det] >> p.id) & 1:
				hits[z.det] |= 1 << p.id
				# с самой катушки бросает туда, куда смотришь
				_throw(p, z.d if z.d >= 0 else p.face, throw_from(z.k, z.force), z.owner, "push", {"k": z.k})
	var keep: Array[Zap] = []
	for z in zaps:
		z.ttl -= 1
		if z.ttl > 0:
			keep.append(z)
	zaps = keep

func _break(c: Vector2i, by: int, d: int) -> void:
	grid[c.y * W + c.x] = FLOOR
	events.append({"e": "break", "c": c, "p": by, "d": d})
	if loot.has(c):
		items[c] = loot[c]
		loot.erase(c)
		events.append({"e": "item", "c": c, "kind": items[c]})

# ---------- край и конец ----------
func _crumble() -> void:
	if tick == next_crumble and crumbled < order.size():
		for c: Vector2i in order[crumbled]:
			warn[c] = tick + CRUMBLE_WARN
		crumbled += 1
		next_crumble += CRUMBLE_EVERY
		if crumbled == order.size() - FINAL_GROUPS:
			next_crumble += FINAL_HOLD
		events.append({"e": "warn"})
	for c: Vector2i in warn.keys():
		if warn[c] == tick:
			warn.erase(c)
			items.erase(c)
			loot.erase(c)
			grid[c.y * W + c.x] = VOID
			events.append({"e": "crumble", "c": c})
			var d := device_at(c)
			if d != null:
				devices.erase(d)
				players[d.owner].devices -= 1
				events.append({"e": "lost", "id": d.id})

func _falls() -> void:
	var alive := 0
	var fallen: Array[Player] = []
	for p in players:
		if p.state == OUT:
			continue
		if p.state != FLY and at(p.cell()) == VOID:
			fallen.append(p)
		else:
			alive += 1
	for p in fallen:
		_set_state(p, OUT)
		p.place = alive + 1
	for p in fallen:
		var by := p.last_by if tick - p.last_at <= CREDIT else -1
		if by >= 0 and by != p.id:
			players[by].kills += 1
		events.append({"e": "fall", "p": p.id, "by": by, "d": p.dir, "chain": p.chain})
	if alive <= 1:
		over = true
		for p in players:
			if p.state != OUT:
				winner = p.id
				p.place = 1
		if alive == 0:
			_tiebreak(fallen)
		events.append({"e": "over", "winner": winner})

## Последние упали одновременно: побеждает тот, у кого больше выбиваний.
func _tiebreak(last: Array[Player]) -> void:
	var top := 0
	for p in last:
		top = maxi(top, p.kills)
	var best := last.filter(func(p): return p.kills == top)
	if best.size() == 1:
		winner = best[0].id
		for p in last:
			p.place = 1 if p.id == winner else 2

func state_hash() -> int:
	var s := [tick, grid, crumbled, winner, items]
	for p in players:
		s.append_array([p.x, p.y, p.state, p.t, p.face, p.devices, p.kills, p.place, p.up])
	for d in devices:
		s.append_array([d.id, d.c, d.fuse, d.force, d.age, d.held])
	for w in waves:
		s.append_array([w.det, w.c, w.d, w.k, w.t])
	return hash(s)
