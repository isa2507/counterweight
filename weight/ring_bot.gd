class_name RingBot
extends WeightBot
## Бот для «Выбей с арены». Ввод такой же, как у игрока: стик, бросок с прицелом, отбор, «К ядру», рывок.
## Держит за спиной плиту, ищет удар, после которого враг улетит за край, уходит рывком и спасается цепью.

var plans := {}               # что решил делать с летящим ядром: dash, parry, grab, step
var grip := -1                # решил ли бороться, когда повис: -1 ещё не думал, 0 нет, 1 да
var hung := 0                 # сколько тиков уже висит
var sway := 0.0
var box := -1                 # цель - ящик или сундук, а не боец
var dashes := true            # для замеров
var saves := true
var idle := 0

func _init(id: int, s: int, k: float) -> void:
	super(id, s, k)
	sleep = rng.randi_range(100, 200)

func _mood() -> void:
	super._mood()
	miss = int(rng.randfn(0.0, lerpf(260, 45, skill)))

func think(sim: Weight) -> Array:
	var r := sim as Ring
	var p := r.players[me]
	if not p.alive:
		press = false
		hung = 0
		grip = -1
		return [0, 0, 0, -1, 0, 0, 0]
	sleep = maxi(0, sleep - 1)
	if p.fall > 0: return _climb(r, p)
	grip = -1
	hung = 0
	plan -= 1
	var here := Weight.cell(p.x, p.y)
	if (plan <= 0 or here == goal) and r.tick % 4 == me:
		plan = 10
		_heat_map(r)
		_flood(r, here)
		goal = _place(r, p, here)
	var go := _follow(r, p, here)
	if calm and not tutor: return [int(go.x * 45), int(go.y * 45), 0, -1, 0, 0, 0]
	if tutor:
		_lesson(r, p)
		return [int(go.x * 60), int(go.y * 60), int(press), aim, 0, 0, 0]
	var foe := _nearest(r, p)
	jump = false
	_arms(r, p, foe)
	var grab := 0
	var dash := 0
	if foe != null and skill > 0.25 and r.near(p, foe.x, foe.y, 17000):               # вплотную удар слабый: отойти
		var v := Vector2(p.x - foe.x, p.y - foe.y).normalized()
		for turn_: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
			var w := v.rotated(turn_)
			if r.under(p.x + int(w.x * 11000), p.y + int(w.y * 11000)) and not r._blocked(p.x + int(w.x * 3000), p.y + int(w.y * 3000)):
				go = w
				break
	elif foe != null and go.length() < 0.1 and r.near(p, foe.x, foe.y, 60000):      # в бою не стоит на месте
		if r.tick % 40 == me * 7: sway = -1.0 if rng.randf() < 0.5 else 1.0
		var v := Vector2(foe.x - p.x, foe.y - p.y).normalized().orthogonal() * sway
		if r.under(p.x + int(v.x * 9000), p.y + int(v.y * 9000)): go = v * (0.4 + 0.5 * skill)
	var c := _coming(r, p)
	if c != null:
		var v := Vector2(c.vx, c.vy)
		var left := (Vector2(p.x - c.x, p.y - c.y).length() - 6600.0) / maxf(1.0, v.length())
		match plans[c.id]:
			"grab":
				go = Vector2(c.x - p.x, c.y - p.y).normalized() * 0.4
				if left <= rng.randfn(3.0, lerpf(7.0, 2.0, skill)): grab = 1
			"parry":
				if left < 40: _meet(r, p, c)
			"dash":
				go = _side(r, p, c, v)
				if left < 10 and r.can_dash(p): dash = 1
			_: go = _side(r, p, c, v)
	if dash == 0 and p.forge == Weight.SPEED and foe != null and foe.safe < 4 and r.can_dash(p) and rng.randf() < 0.2 * skill + 0.05:      # Таран: рывок сквозь врага
		var d := Vector2(foe.x - p.x, foe.y - p.y)
		if d.length() < 21000:
			go = d.normalized()
			dash = 1
	if dash == 1:
		if not dashes: dash = 0
		else: go = _safe_way(r, p, go)
		if go == Vector2.ZERO: dash = 0
	return [int(go.x * 100), int(go.y * 100), int(press), aim, grab, int(jump), dash]

## Повис над провалом: цепь, если ядро на плите, иначе рывок к ближайшему краю.
func _climb(r: Ring, p: Weight.Player) -> Array:
	press = false
	hung += 1
	if grip < 0: grip = int(saves and rng.randf() < lerpf(0.25, 0.96, skill))
	if grip == 0 or hung < lerpf(22, 7, skill): return [0, 0, 0, -1, 0, 0, 0]
	if r.can_pull(p): return [0, 0, 0, -1, 0, 1, 0]
	if dashes and r.can_dash(p):
		var best := 23000.0
		var way := Vector2.ZERO
		for i in r.tiles.size():
			if r.tiles[i] == 0 or r.cells[i] != Weight.FREE: continue
			var m := Weight.mid(i)
			var d := Vector2(m.x - p.x, m.y - p.y)
			if d.length() < best + 4000.0 and d.length() < 27000.0:
				best = d.length()
				way = d.normalized()
		if way != Vector2.ZERO: return [int(way.x * 100), int(way.y * 100), 0, -1, 0, 0, 1]
	return [0, 0, 0, -1, 0, 0, 0]

func _heat_map(r: Ring) -> void:
	hot.clear()
	for i: int in r.lit:
		for c: int in r.cross(i): hot[c] = true
	for e: Dictionary in r.drops: hot[e.c] = true
	for i: int in r.grates:
		for ahead: int in [0, 25, 50, 70].slice(0, 2 + int(skill * 3)):
			if r.vent(i, ahead).x > 1 and r.cells[i] == Weight.FREE: hot[i] = true
	for i: int in r.doom:
		if r.doom[i] < lerpf(70, 145, skill): hot[i] = true

## Сколько рядом провала: 0 - середина плиты, 1 - самый край.
var rims := PackedFloat32Array()      # края меняются редко: считаем, когда плита покраснела или упала
var rims_of := -1
func _verge(r: Ring, x: int, y: int) -> float:
	var now := r.tiled * 1000 + r.doom.size()
	if now != rims_of:
		rims_of = now
		rims.resize(r.tiles.size())
		for i in r.tiles.size(): rims[i] = _rim(r, i % W, i / W)
	return rims[y * W + x] if x >= 0 and y >= 0 and x < W and y < Weight.H else 1.8

func _rim(r: Ring, x: int, y: int) -> float:
	var n := 0
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if not r.deck(x + dx, y + dy) or r.doom.has((y + dy) * W + x + dx): n += 1
	return n / 5.0

func _place(r: Ring, p: Weight.Player, here: int) -> int:
	if hot.has(here):
		var near := -1
		for i in dist.size():
			if dist[i] > 0 and not hot.has(i) and (near < 0 or dist[i] < dist[near]): near = i
		return near if near >= 0 else here
	if calm:
		if goal >= 0 and goal != here and dist[goal] > 0 and rng.randf() > 0.08: return goal
		var to := rng.randi() % dist.size()
		return to if dist[to] > 0 and _verge(r, to % W, to / W) < 0.3 else here
	var core := r.cores[me]
	var armed := core.by == me and (core.state == Weight.HOME or core.state == Weight.HOLD)
	var foe := _nearest(r, p)
	var best := -1e9
	var out := here
	var fear := (1.2 + 5.0 * p.crack / 100.0) * (0.35 + 0.75 * skill)
	var gifts := {}
	if picks:
		for it: Dictionary in r.items:
			if r.wants(p, it.kind): gifts[Weight.cell(it.x, it.y)] = gifts.get(Weight.cell(it.x, it.y), 0.0) + (9.0 if it.kind >= Ring.TOOL else (4.0 + 0.05 * p.crack if it.kind == Weight.PLATE else 5.0)) * greed
	var spots: Array[Vector2] = []
	var coef: Array[float] = []                      # безоружен: насколько держаться дальше; вооружён: насколько тянет
	var wish: Array[float] = []                      # удобное расстояние
	for q in r.players:
		if q.id == me or not q.alive: continue
		var bare := r.cores[q.id].by != q.id or not r.cores[q.id].state in [Weight.HOME, Weight.HOLD]
		spots.append(Vector2(q.x, q.y) / U)
		coef.append((clampf(1.0 + (rush - 1.0) * 0.3, 0.2, 2.2) + 0.02 * q.crack + (1.2 if bare else 0.0)) * 2.4 if armed else (0.6 if bare else 1.6))
		wish.append(3.4 + 0.5 * gap - (0.6 if bare else 0.0))
	var keep := 2.2 * (0.4 + skill)
	var wary := foe != null and skill > 0.3
	var foe_at := Vector2(foe.x, foe.y) / U if foe != null else Vector2.ZERO
	var toss := r.throw_of(p, 2) / float(U)
	_verge(r, 0, 0)
	for i in dist.size():
		if dist[i] < 0: continue
		var x := i % W
		var y := i / W
		var at := Vector2(x + 0.5, y + 0.5)
		var v := -0.75 * dist[i] + rng.randf() * 1.0 - fear * rims[i] - 0.12 * absf(x - 7) - 0.2 * absf(y - 4)
		if gifts.has(i): v += gifts[i]
		for k in spots.size():
			var d := at.distance_to(spots[k])
			if not armed: v -= maxf(0.0, 3.6 - d) * coef[k]
			else: v += coef[k] * clampf(1.0 - absf(d - wish[k]) / 7.0, 0, 1) - maxf(0.0, 2.6 - d) * keep
		if wary:                                        # за спиной должна быть плита: туда понесёт удар
			var end := at + (at - foe_at).normalized() * toss
			if not r.deck(int(floorf(end.x)), int(floorf(end.y))): v -= 0.8 * fear
		if v > best:
			best = v
			out = i
	return out

## Чужое ядро летит в меня, и я успел его заметить. Что с ним делать, решается один раз.
func _coming(r: Ring, p: Weight.Player) -> Weight.Core:
	var out: Weight.Core = null
	var near := 1e9
	for c in r.cores:
		if not c.hits() or c.by == me:
			seen.erase(c.id)
			plans.erase(c.id)
			continue
		var d := Vector2(p.x - c.x, p.y - c.y)
		var v := Vector2(c.vx, c.vy)
		if v.length_squared() < 1.0: continue
		var t := d.dot(v) / v.length_squared()
		if t < 0 or t > 60 or (d - v * t).length() > 7600: continue
		if not seen.has(c.id):
			seen[c.id] = r.tick
			var k := rng.randf()
			var own := r.cores[me]
			var way := "step"
			if grabs and k < maxf(0.0, 0.16 * skill - 0.04 + 0.5 * brave_) and p.core < 0 and p.grab_cd == 0: way = "grab"
			elif parries and k < 0.42 * skill + parry_ and (own.state == Weight.HOME or p.core == me): way = "parry"
			elif dashes and rng.randf() < 0.25 + 0.65 * skill and r.can_dash(p): way = "dash"
			plans[c.id] = way
		if r.tick - seen[c.id] < react * 0.6: continue
		if t < near:
			near = t
			out = c
	return out

func _meet(r: Ring, p: Weight.Player, c: Weight.Core) -> void:
	var own := r.cores[me]
	if p.core == me:
		press = own.wound < r.rules.wind
		aim = Weight.angle(c.x - p.x, c.y - p.y)
	elif p.core < 0 and own.state == Weight.HOME and not p.down:
		press = true
		aim = Weight.angle(c.x - p.x, c.y - p.y)

func _side(r: Ring, p: Weight.Player, c: Weight.Core, v: Vector2) -> Vector2:
	var n := v.orthogonal().normalized()
	var off := Vector2(p.x - c.x, p.y - c.y).dot(n)
	var way := n * (signf(off) if absf(off) > 300 else float(side))
	for w: Vector2 in [way, -way]:
		var x := p.x + int(w.x * 8000)
		var y := p.y + int(w.y * 8000)
		if r.under(x, y) and not r._blocked(p.x + int(w.x * 3000), p.y + int(w.y * 3000)): return w
	return way

## Рывок не должен кончиться в провале.
func _safe_way(r: Ring, p: Weight.Player, way: Vector2) -> Vector2:
	var far := float(Weight.per(r.rules.dash_v)) * int(r.rules.dash)
	for turn_: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4, PI]:
		var w := way.rotated(turn_)
		if w == Vector2.ZERO: w = Vector2.RIGHT.rotated(turn_)
		var ok := true
		for k: float in [0.75, 1.0]:
			var x := p.x + int(w.x * far * k)
			var y := p.y + int(w.y * far * k)
			if not r.under(x, y) or (r.doom.has(Weight.cell(x, y)) and r.doom[Weight.cell(x, y)] < 40): ok = false
		if ok or (turn_ == 0.0 and rng.randf() > 0.55 + skill * 0.45): return w      # новичок иногда ныряет за край сам
	return Vector2.ZERO

func _arms(r: Ring, p: Weight.Player, foe: Weight.Player) -> void:
	var c := r.cores[me]
	if p.core >= 0:
		press = true
		if aim < 0: aim = p.face
		var turn := lerpf(80, 210, skill)
		var lv := r.level(r.cores[p.core].heat)
		var to := _pick(r, p, lv)
		if to >= 0: box = -1
		elif box >= 0:
			to = _at_box(r, p, box)
			if to < 0: box = -1
		if to < 0:
			steady = 0
			if r.cores[p.core].over > 40:
				press = false
				aim = Weight.CANCEL if p.core == me else aim
			return
		var off := Weight.turn(to + miss - aim)
		aim = (aim + clampi(off, -int(turn), int(turn))) & (Weight.N - 1)
		steady = steady + 1 if absi(off) < 60 else 0
		if box >= 0:
			if steady > 2 and lv >= job_lv: _loose()
			return
		if steady > react / 4 and (lv >= want or p.core != me or _sends or r.cores[p.core].over > 30 or (foe != null and r.near(p, foe.x, foe.y, 21000) and lv >= mini(want, 2))): _loose()
		return
	press = false
	if p.pull > 0 or p.hook: return
	if c.by == me and (c.state == Weight.LIE or c.state == Weight.FLY):
		if pulls and c.state == Weight.LIE and p.pull_cd == 0 and foe != null and rng.randf() < 0.05 * skill * leaps * 4.0 and r.can_pull(p):
			var f := Vector2(foe.x - c.x, foe.y - c.y).length()
			if f < 32000 and f > 7000 and foe.crack >= p.crack - 20 and _verge(r, c.x / U, c.y / U) < 0.7:      # догнать по цепи и ударить с горячим ядром
				jump = true
				return
		if p.down: return
		if skill > 0.3 and rng.randf() < 0.10 * skill * minf(yanks, 1.5) + 0.02 and not r.yank_targets(c).is_empty(): press = true
		elif c.state == Weight.LIE and rng.randf() < 0.03 + 0.09 * skill: press = true
		if press: sleep = 4
		return
	if c.state != Weight.HOME or c.by != me: return
	if c.warm > 0 and foe != null and r.near(p, foe.x, foe.y, 50000):
		press = true
		want = c.warm_lv
		aim = Weight.angle(foe.x - p.x, foe.y - p.y)
		return
	if sleep > 0: return
	if foe != null and r.near(p, foe.x, foe.y, r.reach(p) + 3000) and foe.safe < 40:
		box = -1
		if taps:
			if not r.near(p, foe.x, foe.y, 34000): return
			want = 1
		press = true
		aim = Weight.angle(foe.x - p.x, foe.y - p.y)
		steady = 0
		return
	if rng.randf() < 0.04 * greed: box = _find_box(r, p)
	else: box = -1
	if box >= 0:
		press = true
		aim = p.face
		steady = 0

func _loose() -> void:
	press = false
	box = -1
	steady = 0
	sleep = int(rng.randi_range(int(lerpf(100, 26, skill)), int(lerpf(260, 100, skill))) * pause)
	_mood()

## Угол на лучшую цель с упреждением. Дороже всего та, что после удара улетит за край.
var _sends := false
func _pick(r: Ring, p: Weight.Player, lv: int) -> int:
	if r.tick - _at < 4: return _to
	_at = r.tick
	_to = -1
	_sends = false
	var v := float(Weight.per(r.rules.fly[lv - 1]))
	var best := 1e18
	for q in r.players:
		if q.id == me or not q.alive or q.safe > 30 or q.fall > 0: continue
		var d := Vector2(q.x - p.x, q.y - p.y)
		if d.length() > r.reach(p) + 4000: continue
		var lead := d + Vector2(q.vx, q.vy) * (d.length() / v) * clampf(skill * 1.15, 0, 1)
		var end := Vector2(q.x, q.y) + lead.normalized() * r.throw_of(q, lv)
		var out := not r.under(int(end.x), int(end.y))
		var worth := d.length() * (1.0 - 0.5 * float(out) * skill) * (0.75 if q.core >= 0 or q.stun > 0 or q.dash_cd > 40 else 1.0)
		if worth > best: continue
		var a := Weight.angle(int(lead.x), int(lead.y))
		if not _line(r, p, a, lv, Vector2(p.x, p.y) + lead): continue
		best = worth
		_to = a
		_sends = out and rng.randf() < skill
	return _to

func _find_box(r: Ring, p: Weight.Player) -> int:
	var best := 46000.0
	var out := -1
	for i in r.cells.size():
		if r.cells[i] != Weight.CRATE and r.cells[i] != Weight.CHEST: continue
		var m := Weight.mid(i)
		var d := Vector2(m.x - p.x, m.y - p.y).length() * (0.5 if r.cells[i] == Weight.CHEST else 1.0)
		if d < best and _at_box(r, p, i) >= 0:
			best = d
			out = i
	job_lv = 2 if out >= 0 and r.cells[out] == Weight.CHEST else 1
	return out

func _at_box(r: Ring, p: Weight.Player, i: int) -> int:
	if r.cells[i] != Weight.CRATE and r.cells[i] != Weight.CHEST: return -1
	var m := Weight.mid(i)
	var d := Vector2i(m.x - p.x, m.y - p.y)
	if Vector2(d).length() > r.reach(p) + 5000 or r.cast(p.x, p.y, d.x, d.y).z != i: return -1
	return Weight.angle(d.x, d.y)
