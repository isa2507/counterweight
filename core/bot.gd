class_name Bot
extends RefCounted
## Бот видит то же, что игрок, и выдаёт такой же ввод: стик и кнопка.

const STEP := 7              # тиков на клетку
var id: int
var skill: float             # 0..1
var rng := RandomNumberGenerator.new()
var goal := Vector2i(-1, -1)
var goal_until := 0
var out := Vector3i.ZERO
var ignored := {}            # устройства, которые бот "не заметил"
var danger := {}             # клетка -> Vector2i(с, по) в тиках от текущего момента
var next_attack := 0

func _init(player_id: int, seed_value: int, skill_value: float) -> void:
	id = player_id
	skill = skill_value
	rng.seed = seed_value
	next_attack = rng.randi_range(75, 150)   # разойтись со стартов

func think(sim: Sim) -> Vector3i:
	var me := sim.players[id]
	if me.state != Sim.WALK:
		return Vector3i.ZERO
	out.z = 0
	if (sim.tick + id) % 3 != 0:
		return out
	var c := me.cell()
	danger = _danger(sim, Vector2i(-1, -1))
	var reach := _flood(sim, c)
	if danger.has(c):
		goal = _safest(sim, reach)
		goal_until = sim.tick + 6
	else:
		if sim.tick >= next_attack and me.devices < Sim.MAX_DEVICES:
			var v := _value(sim, c)
			if v > 0.9 and _can_escape(sim, c):
				out.z = 1
				next_attack = sim.tick + rng.randi_range(20, 45) + int((1.0 - skill) * 60)
				danger = _danger(sim, c)
				reach = _flood(sim, c)
				goal = _safest(sim, reach)
				goal_until = sim.tick + 15
		if goal == c or sim.tick >= goal_until or not reach.has(goal) or danger.has(goal):
			goal = _pick(sim, reach, c)
			goal_until = sim.tick + rng.randi_range(20, 45)
	var s := _first_step(reach, c, goal)
	if s == Vector2i.ZERO:
		# Вернуться на центр клетки, чтобы не стоять на границе.
		var ox := me.x - c.x * Sim.U
		var oy := me.y - c.y * Sim.U
		if absi(ox) > 150: s = Vector2i(-signi(ox), 0)
		elif absi(oy) > 150: s = Vector2i(0, -signi(oy))
	out.x = s.x * 100
	out.y = s.y * 100
	return out

func _danger(sim: Sim, extra: Vector2i) -> Dictionary:
	var devs := []
	for d in sim.devices:
		if not ignored.has(d.id):
			ignored[d.id] = d.owner != id and rng.randf() < 0.22 * (1.0 - skill)
		var react := 6 + int((1.0 - skill) * 14)
		if ignored[d.id] and d.fuse > 12:
			continue
		if d.owner != id and Sim.FUSE - d.fuse < react:
			continue
		devs.append([d.c, d.fuse])
	if extra.x >= 0:
		devs.append([extra, Sim.FUSE])
	devs.sort_custom(func(a, b): return a[1] < b[1])
	var res := {}
	for i in devs.size():
		var o: Vector2i = devs[i][0]
		var f: int = devs[i][1]
		_mark(res, o, f, f + 5)
		for dir in 4:
			var a := sim.arm(o, dir)
			for k in a.cells.size():
				var cc: Vector2i = a.cells[k]
				var h: int = f + (k + 1) * Sim.WAVE_STEP
				_mark(res, cc, h, h + 5)
				for j in range(i + 1, devs.size()):
					if devs[j][0] == cc:
						devs[j][1] = mini(devs[j][1], h)
	for z in sim.zaps:
		_mark(res, z.c, 0, z.ttl + 1)
	for w in sim.waves:
		for k in range(w.k + 1, Sim.RANGE + 1):
			_mark(res, w.c + Sim.DIRS[w.d] * k, 0, 10)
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
func _flood(sim: Sim, start: Vector2i) -> Dictionary:
	var seen := {start: [0, start]}
	var q: Array[Vector2i] = [start]
	var i := 0
	while i < q.size():
		var c := q[i]
		i += 1
		var n: int = seen[c][0] + 1
		if n > 12:
			continue
		for d in Sim.DIRS:
			var nc := c + d
			if seen.has(nc) or not sim.walkable(nc):
				continue
			if danger.has(nc):
				var w: Vector2i = danger[nc]
				var arr := n * STEP
				if arr + STEP + 8 > w.x and arr - 6 < w.y:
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

func _safest(sim: Sim, reach: Dictionary) -> Vector2i:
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

func _can_escape(sim: Sim, c: Vector2i) -> bool:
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

## Насколько выгодно поставить устройство в клетку c.
func _value(sim: Sim, c: Vector2i) -> float:
	var v := 0.0
	for dir in 4:
		var a := sim.arm(c, dir)
		for p in sim.players:
			if p.id == id or p.state == Sim.OUT:
				continue
			var pc := p.cell()
			for cc: Vector2i in a.cells:
				var near := absi(cc.x - pc.x) + absi(cc.y - pc.y)
				if near == 0:
					v += 3.0 if a.lethal else (1.0 if a.wall else 0.5)
				elif near == 1:
					v += 0.7 if a.lethal else 0.15
	return v

func _edge(sim: Sim, c: Vector2i) -> float:
	var n := 0.0
	for d in Sim.DIRS:
		if sim.at(c + d) == Sim.VOID or sim.warn.has(c + d):
			n += 1.0
	return n

func _pick(sim: Sim, reach: Dictionary, from: Vector2i) -> Vector2i:
	var best := from
	var bs := -1e9
	var late := sim.tick > Sim.CRUMBLE_START - 150
	for c: Vector2i in reach:
		if danger.has(c):
			continue
		var s: float = _value(sim, c) * 1.2 - reach[c][0] * 0.18 - _edge(sim, c) * 0.35 + rng.randf() * (1.6 - skill)
		if late:
			s -= (absi(c.x - Sim.W / 2) + absi(c.y - Sim.H / 2)) * 0.25
		if s > bs:
			bs = s
			best = c
	return best
