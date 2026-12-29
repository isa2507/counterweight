class_name FightBot
extends RefCounted
## Бот для новой боевой системы. Видит то же, что игрок, и выдаёт такой же ввод: стик и кнопка.

var id: int
var skill: float              # 0..1
var rng := RandomNumberGenerator.new()
var goal := Vector2i(-1, -1)
var goal_until := 0
var out := Vector3i.ZERO
var ignored := {}             # катушки, которые бот "не заметил"
var danger := {}              # клетка -> Vector2i(с, по) в тиках от текущего момента
var next_attack := 0
static var beat := 1          # в каком порядке боты думают; -1 - для проверки честности
var stride := 7               # тиков на клетку

func _init(player_id: int, seed_value: int, skill_value: float) -> void:
	id = player_id
	skill = skill_value
	rng.seed = seed_value
	next_attack = rng.randi_range(20, 60)

func think(sim: Fight) -> Vector3i:
	var me := sim.players[id]
	if me.state != Fight.WALK:
		return Vector3i.ZERO
	out.z = 2 if out.z & 3 and sim.rules.hold else 0
	if posmod(sim.tick + id * beat, 3) != 0:
		return out
	stride = ceili(float(Fight.U) / sim.pace(me))
	var c := me.cell()
	danger = _danger(sim, Vector2i(-1, -1))
	var reach := _flood(sim, c)
	if out.z & 2 and _strike(sim, c):
		out.z = 0
	if danger.has(c):
		goal = _safest(sim, reach)
		goal_until = sim.tick + 6
	else:
		if out.z == 0 and sim.tick >= next_attack and me.devices < sim.coils(me):
			var v := _value(sim, c, sim.power(me))
			if v > 0.15 and v < 2.5:
				v += _squeeze(sim, c)
			if v > 0.9 and _can_escape(sim, c):
				out.z = 3 if sim.rules.hold else 1
				next_attack = sim.tick + rng.randi_range(18, 40) + int((1.0 - skill) * 60)
				danger = _danger(sim, c)
				reach = _flood(sim, c)
				goal = _safest(sim, reach)
				goal_until = sim.tick + 15
		if goal == c or sim.tick >= goal_until or not reach.has(goal) or danger.has(goal):
			goal = _choose(sim, reach, c)
			goal_until = sim.tick + rng.randi_range(20, 45)
	var s := _first_step(reach, c, goal)
	if s == Vector2i.ZERO:
		var ox := me.x - c.x * Fight.U            # вернуться на центр клетки
		var oy := me.y - c.y * Fight.U
		if absi(ox) > 150: s = Vector2i(-signi(ox), 0)
		elif absi(oy) > 150: s = Vector2i(0, -signi(oy))
	out.x = s.x * 100
	out.y = s.y * 100
	return out

## Удерживает катушку: пора отпускать, если соперник на линии, а сам в стороне.
func _strike(sim: Fight, c: Vector2i) -> bool:
	for d in sim.devices:
		if d.owner == id and d.held:
			if d.age < 12:
				return false
			for dir in 4:
				var cells := sim.lane(d.c, dir)
				if c in cells or c == d.c:
					return false
			return _value(sim, d.c, d.force, true) >= 0.6
	return true

func _danger(sim: Fight, extra: Vector2i) -> Dictionary:
	var devs := []
	for d in sim.devices:
		if not ignored.has(d.id):
			ignored[d.id] = d.owner != id and rng.randf() < 0.22 * (1.0 - skill)
		var react := 6 + int((1.0 - skill) * 14)
		if ignored[d.id] and d.fuse > 12:
			continue
		if d.owner != id and d.age < react:
			continue
		var left: int = sim.rules.hold_max - d.age
		if not d.held:
			devs.append([d.c, d.fuse, 0])
		elif d.owner == id:                        # свою отпускаю сам, она подождёт
			devs.append([d.c, left, 0])
		else:
			devs.append([d.c, maxi(sim.rules.release, sim.rules.hold_min - d.age), left])
	if extra.x >= 0:
		devs.append([extra, sim.rules.fuse, 0])
	devs.sort_custom(func(a, b): return a[1] < b[1])
	var res := {}
	for i in devs.size():
		var o: Vector2i = devs[i][0]
		var f: int = devs[i][1]
		var late: int = devs[i][2]                  # удерживаемая может сработать в любой момент
		_mark(res, o, f, f + 5 + late)
		for dir in 4:
			var cells := sim.lane(o, dir)
			for k in cells.size():
				var h: int = f + sim.rules.wave[k]
				_mark(res, cells[k], h, h + 5 + late)
				for j in range(i + 1, devs.size()):
					if devs[j][0] == cells[k]:
						devs[j][1] = mini(devs[j][1], h)
	for z in sim.zaps:
		_mark(res, z.c, 0, z.ttl + 1)
	for w in sim.waves:
		var cells := sim.lane(w.c, w.d)
		for k in range(w.k, cells.size()):
			_mark(res, cells[k], 0, 10)
	for cc in sim.warn:
		_mark(res, cc, sim.warn[cc] - sim.tick - 2, 99999)
	return res

func _mark(res: Dictionary, c: Vector2i, a: int, b: int) -> void:
	if res.has(c):
		var o: Vector2i = res[c]
		res[c] = Vector2i(mini(o.x, a), maxi(o.y, b))
	else:
		res[c] = Vector2i(a, b)

## Поиск в ширину с учётом времени: клетка -> [шагов, откуда].
func _flood(sim: Fight, start: Vector2i, block := Vector2i(-9, -9)) -> Dictionary:
	var seen := {start: [0, start]}
	var q: Array[Vector2i] = [start]
	var i := 0
	while i < q.size():
		var c := q[i]
		i += 1
		var n: int = seen[c][0] + 1
		if n > 12:
			continue
		for d in Fight.DIRS:
			var nc := c + d
			if seen.has(nc) or nc == block or not sim.walkable(nc):
				continue
			if danger.has(nc):
				var w: Vector2i = danger[nc]
				var arr := n * stride
				if arr + stride + 8 > w.x and arr - 6 < w.y:
					continue
			seen[nc] = [n, c]
			q.append(nc)
	return seen

func _first_step(reach: Dictionary, from: Vector2i, to: Vector2i) -> Vector2i:
	if not reach.has(to) or to == from:
		return Vector2i.ZERO
	var c := to
	while reach[c][1] != from:
		c = reach[c][1]
	return c - from

func _safest(sim: Fight, reach: Dictionary) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bs := -1e9
	for c in reach:
		var s: float = -reach[c][0] * 1.0 + rng.randf() * 0.8 - _edge(sim, c) * 0.5
		if danger.has(c):
			s -= 50.0 - danger[c].x * 0.1
		if s > bs:
			bs = s
			best = c
	return best

func _can_escape(sim: Fight, c: Vector2i) -> bool:
	var keep := danger
	danger = _danger(sim, c)
	var r := _flood(sim, c)
	var ok := false
	for k in r:
		if not danger.has(k):
			ok = true
			break
	danger = keep
	return ok

## Насколько выгодно поставить катушку в клетку c: кого и куда она выбросит, какие ящики откроет.
func _value(sim: Fight, c: Vector2i, force: int, now := false) -> float:
	var v := 0.0
	for dir in 4:
		var cells := sim.lane(c, dir)
		for k in cells.size():
			var cc := cells[k]
			if sim.at(cc) == Fight.CRATE:
				v += 0.0 if now else 0.95
				continue
			var f := {}
			for p in sim.players:
				if p.id == id or p.state == Fight.OUT:
					continue
				var pc := p.cell()
				var near := absi(cc.x - pc.x) + absi(cc.y - pc.y)
				if near > (0 if now else 1):
					continue
				if f.is_empty():
					f = sim.flight(cc, dir, sim.throw_from(k + 1, force))
				var gain := 3.0 if f.lethal else (1.0 if f.slam else 0.6)
				v += gain if near == 0 else gain * 0.3
	return v

## Насколько катушка в клетке c запирает соседей: 3 - уйти уже некуда.
func _squeeze(sim: Fight, c: Vector2i) -> float:
	var keep := danger
	var best := 0.0
	for p in sim.players:
		var pc := p.cell()
		if p.id == id or p.state == Fight.OUT or p.state == Fight.FLY or absi(pc.x - c.x) + absi(pc.y - c.y) > 5:
			continue
		danger = _danger(sim, c)
		if not danger.has(pc):
			continue
		var r := _flood(sim, pc, c)
		var way := 99
		for k in r:
			if not danger.has(k):
				way = mini(way, r[k][0])
		best = maxf(best, 3.0 if way == 99 else 0.28 * way * skill)
	danger = keep
	return best

func _edge(sim: Fight, c: Vector2i) -> float:
	var n := 0.0
	for d in Fight.DIRS:
		if sim.at(c + d) == Fight.VOID or sim.warn.has(c + d):
			n += 1.0
	return n

func _choose(sim: Fight, reach: Dictionary, from: Vector2i) -> Vector2i:
	var best := from
	var bs := -1e9
	var late := sim.tick > Fight.CRUMBLE_START - 150
	var force := sim.power(sim.players[id])
	var foes: Array[Vector2i] = []
	for p in sim.players:
		if p.id != id and p.state != Fight.OUT:
			foes.append(p.cell())
	for c: Vector2i in reach:
		if danger.has(c):
			continue
		var s: float = _value(sim, c, force) * 1.2 - reach[c][0] * 0.18 - _edge(sim, c) * 0.35 + rng.randf() * (1.6 - skill)
		if sim.items.has(c):
			s += 2.5
		var near := 99
		for f in foes:
			near = mini(near, absi(f.x - c.x) + absi(f.y - c.y))
		s -= maxf(0.0, near - 2) * 0.16                 # держаться рядом с соперником
		if late:
			s -= (absi(c.x - Fight.W / 2) + absi(c.y - Fight.H / 2)) * 0.25
		if s > bs:
			bs = s
			best = c
	return best
