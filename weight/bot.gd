class_name WeightBot
extends RefCounted
## Бот выдаёт такой же ввод, как игрок: стик и кнопка. Ищет путь между ящиками, реагирует с задержкой и ошибается.

const U := Weight.U
const W := Weight.W
const H := Weight.H
var me := 0
var skill := 0.6
var rng := RandomNumberGenerator.new()
var react := 12               # тиков до ответа на угрозу
var press := false
var sleep := 0
var want := 1200              # накал, с которого готов бросать
var late := -1                # через сколько тиков отпустит, поймав прицел
var seen := {}
var parry := {}               # решил ли перехватывать это ядро
var dist := PackedInt32Array()
var from := PackedInt32Array()
var goal := -1
var plan := 0
var hot := {}                 # клетки, которые накроет взрыв
var side := 1
var picks := true             # для замеров: собирает ли усиления
var parries := true
var calm := false             # разминка: бродит и не нападает

func _init(id: int, s: int, k: float) -> void:
	me = id
	skill = k
	rng.seed = s
	react = int(lerpf(24, 7, k))
	side = 1 if rng.randf() < 0.5 else -1
	_mood()

func _mood() -> void:
	want = int([600, 1400, 2000, 2550][rng.rand_weighted([1.0, 1.6, 1.2, 1.0 + 2.6 * skill])])

func think(sim: Weight) -> Vector3i:
	var p := sim.players[me]
	if not p.alive:
		return Vector3i.ZERO
	sleep = maxi(0, sleep - 1)
	plan -= 1
	var here := Weight.cell(p.x, p.y)
	if plan <= 0 or here == goal:
		plan = 7
		_danger(sim)
		_flood(sim, here)
		goal = _choose(sim, p, here)
	var go := _follow(sim, p, here)
	if calm:
		return Vector3i(int(go.x * 45), int(go.y * 45), 0)
	var foe := _nearest(sim, p)
	_button(sim, p, foe)
	var flee := _dodge(sim, p)
	if flee != Vector2.ZERO: go = flee
	if p.curse == 0 and rng.randf() < skill: go = -go
	return Vector3i(int(go.x * 100), int(go.y * 100), int(press))

func _nearest(sim: Weight, p: Weight.Player) -> Weight.Player:
	var out: Weight.Player = null
	var best := 1e18
	for q in sim.players:
		if q.id != me and q.alive:
			var d := Vector2(q.x - p.x, q.y - p.y).length_squared()
			if d < best:
				best = d
				out = q
	return out

func _danger(sim: Weight) -> void:
	hot.clear()
	for i: int in sim.lit:
		for c: int in sim.cross(i): hot[c] = true
	for b: Dictionary in sim.blasts:
		for c: int in b.cells: hot[c] = true
	for e: Dictionary in sim.drops: hot[e.c] = true
	if sim.phase < Weight.PRESS.size() - 1 and sim.tick > int(sim.rules.press[sim.phase]) * 60 - 200:
		var v: Vector2i = Weight.PRESS[sim.phase + 1]
		for i in W * H:
			if i % W < v.x or i % W >= W - v.x or i / W < v.y or i / W >= H - v.y: hot[i] = true

func _flood(sim: Weight, here: int) -> void:
	dist.resize(W * H)
	dist.fill(-1)
	from.resize(W * H)
	dist[here] = 0
	from[here] = here
	var line := [here]
	var n := 0
	var escape := hot.has(here)
	while n < line.size():
		var i: int = line[n]
		n += 1
		for d in Weight.DIRS:
			var x := i % W + d.x
			var y := i / W + d.y
			if not sim.empty(x, y): continue
			var j := y * W + x
			if dist[j] >= 0 or (hot.has(j) and not escape): continue
			if sim.items.any(func(it): return it.kind == Weight.SKULL and Weight.cell(it.x, it.y) == j) and dist[i] < 9: continue
			dist[j] = dist[i] + 1
			from[j] = i
			line.append(j)

func _choose(sim: Weight, p: Weight.Player, here: int) -> int:
	if hot.has(here):                              # уйти из-под взрыва
		var near := -1
		for i in dist.size():
			if dist[i] > 0 and not hot.has(i) and (near < 0 or dist[i] < dist[near]): near = i
		return near if near >= 0 else here
	if calm:
		return goal if goal >= 0 and goal != here and dist[goal] > 0 else [here, rng.randi() % dist.size()][int(rng.randf() < 0.1)] as int
	var best := -1e9
	var out := here
	var power: int = p.up[0] + p.up[1] + p.up[2]
	var core := sim.cores[me]
	var armed := core.state != Weight.LOOSE and core.by == me
	var late_ := clampf(sim.tick / 4200.0, 0, 1)
	var foe := _nearest(sim, p)
	var fight := foe != null and Vector2(foe.x - p.x, foe.y - p.y).length() < 62000
	var weak := p.hp == 1 and not p.shield
	for it: Dictionary in sim.items:
		var i := Weight.cell(it.x, it.y)
		if picks and dist[i] >= 0 and it.kind != Weight.SKULL and sim.wants(p, it.kind):
			var v: float = (16.0 if it.kind == Weight.SHIELD or it.kind == Weight.PLATE else 12.0) - dist[i]
			if v > best:
				best = v
				out = i
	if not armed:
		var i := Weight.cell(core.x, core.y)
		if dist[i] >= 0 and 14.0 - dist[i] > best:
			best = 14.0 - dist[i]
			out = i
	for i in dist.size():
		if dist[i] < 0: continue
		var x := i % W
		var y := i / W
		var v := -1.0 * dist[i] + rng.randf() * 0.8
		if fight and i == here: v -= 3.0                   # в бою стоять нельзя
		var crates := 0
		for d in Weight.DIRS:
			var k := sim.at(x + d.x, y + d.y)
			if k == Weight.CRATE or k == Weight.CRACK: crates += 1
			elif k == Weight.BOILER: v -= 1.2
		if armed: v += (minf(crates, 2) * 2.6 + (0.5 if crates > 0 else 0.0)) * (1.0 - 0.6 * late_) * (1.0 - power / 14.0)
		for q in sim.players:
			if q.id == me or not q.alive: continue
			var d := Vector2(x + 0.5 - q.x / 10000.0, y + 0.5 - q.y / 10000.0).length()
			var c := sim.cores[q.id]
			var theirs := c.heat if q.core >= 0 else 0
			var mine := core.heat if p.core >= 0 else 0
			if not armed or (theirs > mine + 300 and d < 3.4) or (weak and theirs > 900): v -= maxf(0, 5.0 - d) * 1.6
			elif armed:                                     # держаться на расстоянии броска и давить слабых
				var need := 0.0 if p.curse >= 0 and q.curse < 0 else (2.8 if mine > theirs else (5.0 if weak else 4.0))    # проклятие несут врагу
				var pull := (3.0 + 5.0 * late_ + (4.0 if sim.tick > 1500 and sim.players.filter(func(z): return z.alive).size() == 2 else 0.0) + 1.2 * power + (2.5 if q.hp < p.hp else 0.0) + (3.0 if sim.cores[q.id].state == Weight.LOOSE else 0.0))
				v += pull * clampf(1.0 - absf(d - need) / 9.0, 0, 1)
		if v > best:
			best = v
			out = i
	return out

func _follow(sim: Weight, p: Weight.Player, here: int) -> Vector2:
	if goal < 0 or goal >= dist.size() or dist[goal] < 0:
		return Vector2.ZERO
	var i := goal
	while from[i] != here and i != here and dist[i] > 0: i = from[i]
	var m := Weight.mid(i)
	var d := Vector2(m.x - p.x, m.y - p.y)
	return d.normalized() if d.length() > 900 else Vector2.ZERO

## Кнопка: крошить ящики, ловить момент броска, рвать цепь назад.
func _button(sim: Weight, p: Weight.Player, foe: Weight.Player) -> void:
	var c := sim.cores[me]
	var gap := 1e9 if foe == null else Vector2(foe.x - p.x, foe.y - p.y).length() / U
	if p.core >= 0:
		c = sim.cores[p.core]
		press = true
		if c.spun < 15: return
		if late >= 0:
			late -= 1
			if late < 0:
				press = false
				sleep = rng.randi_range(4, int(lerpf(20, 7, skill)))
				_mood()
			return
		if c.heat >= mini(want, 2500) or (gap < 2.6 and c.heat > 900):
			var a := sim.aim(p, c)
			if a.y >= 0:
				late = maxi(0, int(absf(rng.randfn(0.0, lerpf(5.5, 0.8, skill)))))
			elif skill > 0.4 and c.heat > 700 and sim.tick % 3 == me % 3:        # котёл рядом с врагом
				var t := a.x
				var r := sim.reach(p)
				var h := sim.cast(c.x, c.y, Weight.co(t) * r / Weight.ONE, Weight.si(t) * r / Weight.ONE)
				var tip := Vector2(c.x, c.y) + Vector2.from_angle(t * TAU / Weight.N) * r * minf(1.0, float(h.x) / Weight.T1)
				for it: Dictionary in sim.items:                                      # череп рядом с врагом: разбить
					var s := Vector2(it.x, it.y)
					if it.kind == Weight.SKULL and it.t > 20 and Geometry2D.get_closest_point_to_segment(s, Vector2(c.x, c.y), tip).distance_to(s) < 5000 and s.distance_to(Vector2(p.x, p.y)) > 18000 and sim.players.any(func(q): return q.id != me and q.alive and s.distance_to(Vector2(q.x, q.y)) < 15000):
						late = 0
				if h.x < Weight.T1 and h.z >= 0 and sim.cells[h.z] == Weight.BOILER:
					var zone := sim.cross(h.z)
					if not zone.has(Weight.cell(p.x, p.y)) and sim.players.any(func(q): return q.id != me and q.alive and zone.has(Weight.cell(q.x, q.y))):
						late = 0
		return
	if press and c.state != Weight.BACK:
		press = false
		sleep = maxi(sleep, 3)
	if sleep > 0:
		return
	match c.state:
		Weight.HOME:
			var work := false
			for d in Weight.DIRS:
				var k := sim.at(p.x / U + d.x, p.y / U + d.y)
				if k == Weight.CRATE or k == Weight.CRACK: work = true
			for d in Weight.DIRS:                         # рядом котёл: не поджигать под собой без нужды
				if sim.at(p.x / U + d.x, p.y / U + d.y) == Weight.BOILER and gap > 4.0: work = false
			press = work or gap < 7.0
			if skill > 0.3 and gap < 3.2 and rng.randf() < 0.02 * skill: press = true
		Weight.LIE, Weight.FLY:
			if c.by != me: return
			var cut := false                              # враг между мной и ядром: рывок ударит в спину
			for q in sim.players:
				if q.id != me and q.alive:
					var s := Geometry2D.get_closest_point_to_segment(Vector2(q.x, q.y), Vector2(c.x, c.y), Vector2(p.x, p.y))
					if s.distance_to(Vector2(q.x, q.y)) < 7000: cut = true
			if c.state == Weight.LIE or (cut and skill > 0.5): press = true

## Летит в меня: перехватить или шагнуть в сторону.
func _dodge(sim: Weight, p: Weight.Player) -> Vector2:
	for c in sim.cores:
		if c.by == me or (c.state != Weight.FLY and c.state != Weight.BACK):
			seen.erase(c.id)
			parry.erase(c.id)
			continue
		var d := Vector2(p.x - c.x, p.y - c.y)
		var v := Vector2(c.vx, c.vy)
		if v.length_squared() < 1.0: continue
		var t := d.dot(v) / v.length_squared()
		var miss := d - v * t
		if t < 0 or t > 40 or miss.length() > 9000: continue
		if not seen.has(c.id):
			seen[c.id] = sim.tick
			parry[c.id] = parries and rng.randf() < lerpf(0.02, 0.35, skill)
		if parry[c.id] and p.core < 0:
			if t <= 6 + rng.randi_range(0, int(lerpf(7, 2, skill))): press = true
			continue
		if sim.tick - seen[c.id] < react: continue
		return _clear_side(sim, p, miss if miss.length() > 400 else v.orthogonal() * side)
	for q in sim.players:                          # чужой прицел лёг на меня: уйти с линии
		if q.id == me or not q.alive or q.core < 0: continue
		var c := sim.cores[q.core]
		if c.heat < 700 or sim.aim(q, c).y != me:
			seen.erase(10 + q.id)
			continue
		if not seen.has(10 + q.id): seen[10 + q.id] = sim.tick
		if sim.tick - seen[10 + q.id] < react / 3: continue
		var d := Vector2(p.x - c.x, p.y - c.y)
		return _clear_side(sim, p, d.orthogonal() * c.dir)
	return Vector2.ZERO

## Шаг вбок туда, где есть место.
func _clear_side(sim: Weight, p: Weight.Player, way: Vector2) -> Vector2:
	way = way.normalized()
	for w: Vector2 in [way, -way]:
		if not sim._blocked(p.x + int(w.x * 2500), p.y) or not sim._blocked(p.x, p.y + int(w.y * 2500)): return w
	return way
