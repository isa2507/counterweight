class_name Sim
extends RefCounted
## Правила матча. Без графики, без случайности, только целые числа:
## одинаковый ввод всегда даёт одинаковый результат. Этот же файл пойдёт на сервер.

const TPS := 30
const W := 13
const H := 11
const U := 1000              # единиц в одной клетке
const PLAYERS := 4

# --- Баланс ---
const SPEED := 145           # единиц за тик, около 4.3 клетки/с
const FUSE := 57             # 1.9 с до разряда
const MAX_DEVICES := 2
const RANGE := 3             # клеток в каждую сторону
const LAND := RANGE + 1      # волна всегда выносит на эту клетку от устройства
const WAVE_STEP := 2         # тиков на клетку
const ZAP_TTL := 4           # сколько тиков клетка бьёт током
const FLY_STEP := 3          # тиков полёта на клетку
const STUN := 21             # 0.7 с после удара о стену
const CREDIT := 120          # 4 с выбивание засчитывается последнему толкнувшему
const CRUMBLE_START := 80 * TPS
const CRUMBLE_EVERY := 60    # каждые 2 с падает группа из 1-4 клеток
const CRUMBLE_WARN := 90     # предупреждение за 3 с
const FINAL_GROUPS := 5      # последние группы - финальный островок
const FINAL_HOLD := 20 * TPS # он держится дольше, чтобы решал бой, а не осыпание

enum { FLOOR, WALL, VOID }
enum { WALK, FLY, STUNNED, OUT }
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

# Левая верхняя четверть. Остальное - зеркальные копии, поэтому все старты равны.
const ARENA := [
	"...o...",
	".S....#",
	"...#...",
	"o.....o",
	"..#.#..",
	"......o",
]

class Player:
	var id := 0
	var x := 0
	var y := 0
	var state := WALK
	var face := 0            # индекс в DIRS
	var moving := false
	var t := 0               # тиков в текущем состоянии
	var dur := 0
	var fx := 0
	var fy := 0
	var tx := 0
	var ty := 0
	var slam := false
	var devices := 0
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
	var fuse := FUSE

class Wave:
	var det := 0
	var owner := 0
	var c := Vector2i.ZERO
	var d := 0
	var k := 0
	var t := 0

class Zap:
	var det := 0
	var owner := 0
	var origin := Vector2i.ZERO
	var c := Vector2i.ZERO
	var d := -1
	var ttl := ZAP_TTL

var layout: Array
var tick := 0
var next_crumble := CRUMBLE_START
var grid := PackedByteArray()
var players: Array[Player] = []
var devices: Array[Device] = []
var waves: Array[Wave] = []
var zaps: Array[Zap] = []
var hits := {}               # id разряда -> битовая маска уже задетых игроков
var warn := {}               # клетка -> тик падения
var order: Array = []        # группы клеток в порядке осыпания
var crumbled := 0
var next_id := 1
var over := false
var winner := -1             # -1 при ничьей
var events: Array = []       # события последнего тика для графики и звука

func _init(arena: Array = ARENA) -> void:
	layout = arena
	grid.resize(W * H)
	var spawns: Array[Vector2i] = []
	for y in H:
		for x in W:
			var ch: String = layout[mini(y, H - 1 - y)][mini(x, W - 1 - x)]
			grid[y * W + x] = WALL if ch == "#" else (VOID if ch == "o" else FLOOR)
			if ch == "S":
				spawns.append(Vector2i(x, y))
	for i in PLAYERS:
		var p := Player.new()
		p.id = i
		p.x = spawns[i].x * U
		p.y = spawns[i].y * U
		p.face = 0 if spawns[i].x < W / 2 else 2
		players.append(p)
	_build_order()

func _build_order() -> void:
	var groups := {}
	for y in H:
		for x in W:
			var qx := mini(x, W - 1 - x)
			var qy := mini(y, H - 1 - y)
			var key := Vector2i(qx, qy)
			if not groups.has(key):
				groups[key] = []
			groups[key].append(Vector2i(x, y))
	var keys := groups.keys()
	# Сначала внешнее кольцо, внутри кольца - от углов к серединам сторон.
	keys.sort_custom(func(a, b): return _order_key(a) < _order_key(b))
	for k in keys:
		if layout[k.y][k.x] != "o":
			order.append(groups[k])

func _order_key(q: Vector2i) -> int:
	var dx := W / 2 - q.x
	var dy := H / 2 - q.y
	return mini(q.x, q.y) * 100000 - (dx * dx + dy * dy) * 100 + q.x

func at(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= W or c.y >= H:
		return VOID
	return grid[c.y * W + c.x]

func device_at(c: Vector2i) -> Device:
	for d in devices:
		if d.c == c:
			return d
	return null

func walkable(c: Vector2i) -> bool:
	return at(c) == FLOOR and device_at(c) == null

## Луч устройства: какие клетки бьёт, куда вынесет, есть ли стена, смертелен ли.
func arm(origin: Vector2i, dir: int) -> Dictionary:
	var d := DIRS[dir]
	var cells: Array[Vector2i] = []
	var land := origin
	var wall := false
	for k in range(1, LAND + 1):
		var c := origin + d * k
		if at(c) == WALL:
			wall = true
			break
		land = c
		if k <= RANGE:
			cells.append(c)
	return {"cells": cells, "land": land, "wall": wall, "lethal": at(land) == VOID}

## inputs[i] = Vector3i(стик_x, стик_y, кнопка), стик от -100 до 100.
func step(inputs: Array) -> void:
	events.clear()
	if over:
		return
	tick += 1
	_crumble()
	for n in PLAYERS:
		var p := players[(n + tick) % PLAYERS]     # приоритет чередуется
		var inp: Vector3i = inputs[p.id]
		p.t += 1
		match p.state:
			WALK:
				if inp.z != 0:
					_place(p)
				p.moving = _walk(p, clampi(inp.x, -100, 100), clampi(inp.y, -100, 100))
			STUNNED:
				if p.t >= STUN:
					_set_state(p, WALK)
			FLY:
				p.x = p.fx + (p.tx - p.fx) * p.t / p.dur
				p.y = p.fy + (p.ty - p.fy) * p.t / p.dur
				if p.t >= p.dur:
					if at(p.cell()) != VOID:
						if p.slam:
							_set_state(p, STUNNED)
							events.append({"e": "slam", "p": p.id})
						else:
							_set_state(p, WALK)
							events.append({"e": "land", "p": p.id})
					else:
						_set_state(p, WALK)        # упадёт в _falls
	_devices()
	_waves()
	_falls()

func _set_state(p: Player, s: int) -> void:
	p.state = s
	p.t = 0
	p.moving = false

func _place(p: Player) -> void:
	var c := p.cell()
	if p.devices >= MAX_DEVICES or at(c) != FLOOR or device_at(c) != null:
		return
	var d := Device.new()
	d.id = next_id
	next_id += 1
	d.owner = p.id
	d.c = c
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
	var budget := SPEED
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
		if budget <= 0 or absi(side) > SPEED:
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

func _devices() -> void:
	for d: Device in devices.duplicate():
		d.fuse -= 1
		if d.fuse <= 0 and devices.has(d):
			_detonate(d)

func _detonate(d: Device) -> void:
	devices.erase(d)
	players[d.owner].devices -= 1
	hits[d.id] = 0
	events.append({"e": "boom", "p": d.owner, "c": d.c, "id": d.id})
	_zap(d.id, d.owner, d.c, d.c, -1)
	for i in 4:
		var w := Wave.new()
		w.det = d.id
		w.owner = d.owner
		w.c = d.c
		w.d = i
		waves.append(w)

func _zap(det: int, owner: int, origin: Vector2i, c: Vector2i, dir: int) -> void:
	var z := Zap.new()
	z.det = det
	z.owner = owner
	z.origin = origin
	z.c = c
	z.d = dir
	zaps.append(z)
	events.append({"e": "zap", "p": owner, "c": c, "d": dir})

func _waves() -> void:
	var live: Array[Wave] = []
	for w: Wave in waves.duplicate():
		w.t += 1
		if w.t % WAVE_STEP == 0:
			w.k += 1
			var c := w.c + DIRS[w.d] * w.k
			if at(c) == WALL:
				continue
			_zap(w.det, w.owner, w.c, c, w.d)
			var chain := device_at(c)
			if chain != null:
				var before := waves.size()
				_detonate(chain)
				for i in range(before, waves.size()):
					live.append(waves[i])
			if w.k >= RANGE:
				continue
		live.append(w)
	waves = live
	for z in zaps:
		for p in players:
			if (p.state == WALK or p.state == STUNNED) and p.cell() == z.c and not (hits[z.det] >> p.id) & 1:
				hits[z.det] |= 1 << p.id
				_push(p, z)
	var keep: Array[Zap] = []
	for z in zaps:
		z.ttl -= 1
		if z.ttl > 0:
			keep.append(z)
	zaps = keep

func _push(p: Player, z: Zap) -> void:
	var dir := z.d if z.d >= 0 else p.face      # с самого устройства бросает по взгляду
	var a := arm(z.origin, dir)
	var from := p.cell()
	var land: Vector2i = a.land
	var dist := absi(land.x - from.x) + absi(land.y - from.y)
	p.fx = p.x
	p.fy = p.y
	p.tx = land.x * U
	p.ty = land.y * U
	p.slam = a.wall
	_set_state(p, FLY)
	p.dur = maxi(dist * FLY_STEP, 3)
	p.face = dir
	p.last_by = z.owner
	p.last_at = tick
	events.append({"e": "push", "p": p.id, "by": z.owner, "d": dir})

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
		events.append({"e": "fall", "p": p.id, "by": by})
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
	var s := [tick, grid, crumbled, winner]
	for p in players:
		s.append_array([p.x, p.y, p.state, p.t, p.face, p.devices, p.kills, p.place])
	for d in devices:
		s.append_array([d.id, d.c, d.fuse])
	for w in waves:
		s.append_array([w.det, w.c, w.d, w.k, w.t])
	return hash(s)
