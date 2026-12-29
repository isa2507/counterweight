class_name WeightBot
extends RefCounted
## Бот выдаёт такой же ввод, как игрок: стик и кнопка. Ошибается во времени отпускания и реагирует с задержкой.

const U := Weight.U
var me := 0
var skill := 0.6
var rng := RandomNumberGenerator.new()
var react := 12               # тиков до ответа на угрозу
var spread := 3.0             # разброс момента отпускания, в тиках
var lead := 0.8               # какую часть чужого движения учитывает
var seen := {}                # когда заметил летящее ядро
var press := false
var want := 600               # накал, с которого готов бросать
var off := 0.0
var sleep := 0
var side := 1.0
var picks := true             # для замеров: собирает ли усиления
var thief := true
var spins := true
var calm := false             # разминка: ходит по кругу и не нападает

func _init(id: int, s: int, k: float) -> void:
	me = id
	skill = k
	rng.seed = s
	react = int(lerpf(26, 8, k))
	spread = lerpf(6.5, 1.0, k)
	lead = lerpf(0.0, 1.0, k)
	side = 1.0 if rng.randf() < 0.5 else -1.0

func _new_aim() -> void:
	want = rng.randi_range(250, int(lerpf(1000, 2300, skill)))
	off = rng.randfn(0.0, spread)

func think(sim: Weight) -> Vector3i:
	var p := sim.players[me]
	if not p.alive:
		return Vector3i.ZERO
	if calm:
		var turn := (sim.tick / 150 + me * 3) % 4
		var spot := Vector2([4, 7, 11, 7][turn], [4, 2, 5, 7][turn]) * U + Vector2(U, 0) * 0.5
		var way := spot - Vector2(p.x, p.y)
		return Vector3i(Vector3(way.normalized().x, way.normalized().y, 0) * (45 if way.length() > 4000 else 0))
	sleep = maxi(0, sleep - 1)
	var at := Vector2(p.x, p.y)
	var go := Vector2.ZERO
	var run := _danger(sim, p, at)
	if p.pillar >= 0:                             # облёт: отпускаем после трети круга
		if p.pt > Weight.N * 0.3:
			press = false
		return Vector3i(0, 0, int(press))
	if p.core >= 0:
		var c := sim.cores[p.core]
		press = true
		if c.taut and _fire(sim, p, c):
			press = false
			sleep = 6
		go = _stand(sim, p, at)
	else:
		if press:
			press = false                             # кнопку надо отпустить перед новым нажатием
			sleep = maxi(sleep, 4)
		go = _seek(sim, p, at)
		var t := sim.target(p) if p.lock == 0 and sleep == 0 else -1
		if t >= 0 and t < 100:
			var c := sim.cores[t]
			var d := at.distance_to(Vector2(c.x, c.y))
			var ours := c.holder < 0
			if c.live and c.owner != me:
				if ours:                                 # чужое летит мимо: поймать
					if seen.has(c.id) and sim.tick - seen[c.id] >= react and d < 24000:
						press = true
				elif thief and rng.randf() < lerpf(0.01, 0.12, skill) and d < 24000:
					press = true                           # украсть с чужой дуги
			elif ours and d < 22000:
				press = true
		elif t >= 100 and spins and run != Vector2.ZERO and rng.randf() < 0.1 * skill:
			press = true
	if run != Vector2.ZERO:
		go = run
	go = _around(sim, p, at, go)
	return Vector3i(int(go.x * 100), int(go.y * 100), int(press))

## Летит в меня? Возвращает направление шага в сторону.
func _danger(sim: Weight, p: Weight.Player, at: Vector2) -> Vector2:
	var out := Vector2.ZERO
	var soon := 40.0
	for c in sim.cores:
		if not c.live or c.owner == me or c.holder == me:
			seen.erase(c.id)
			continue
		var d := at - Vector2(c.x, c.y)
		var v := Vector2(c.vx, c.vy)
		if c.holder >= 0:                            # чужая дуга рядом: держать дистанцию
			seen.erase(c.id)
			var q := sim.players[c.holder]
			var e := at - Vector2(q.x, q.y)
			if e.length() < c.r + 9500 and p.core < 0 and not (thief and skill > 0.5):
				out = e.normalized()
			continue
		if v.length_squared() < 1.0:
			continue
		var t := d.dot(v) / v.length_squared()
		var miss := d - v * t
		if t < 0 or t > 45 or miss.length() > 26000:
			continue
		if not seen.has(c.id):
			seen[c.id] = sim.tick
		if sim.tick - seen[c.id] < react or miss.length() > 9000 or t > soon:
			continue
		soon = t
		out = miss.normalized() if miss.length() > 500 else v.orthogonal().normalized() * side
	return out

## Пора ли отпускать: касательная почти легла на упреждённую точку соперника.
func _fire(sim: Weight, p: Weight.Player, c: Weight.Core) -> bool:
	if c.heat < want:
		return false
	var from := Vector2(c.x, c.y)
	var aim := Vector2(Weight.co(sim.tangent(c)), Weight.si(sim.tangent(c)))
	var v := sim.flight(c.heat)
	var w: float = sim.mix(sim.rules.spin, c.heat) * TAU / 360.0 / Weight.TPS * c.dir
	for q in sim.players:
		if q.id == me or not q.alive or q.safe > 20:
			continue
		var to := Vector2(q.x, q.y)
		var d := from.distance_to(to)
		if d > 90000:
			continue
		to += Vector2(q.vx, q.vy) * (d / v) * lead
		var left := aim.angle_to(to - from) / w        # через сколько тиков линия ляжет на цель
		if left < -8.0 or left > off + 0.5:
			continue
		if left < off - 3.0:
			continue
		var h := sim.cast(c.x, c.y, int(to.x - from.x), int(to.y - from.y))
		if h.x < Weight.T1:
			continue
		_new_aim()
		return true
	return false

func _stand(sim: Weight, p: Weight.Player, at: Vector2) -> Vector2:
	var go := Vector2.ZERO
	var c := Vector2(sim.x0 + sim.x1, sim.y0 + sim.y1) / 2
	go += (c - at) / 60000.0
	var best := 1e9
	for q in sim.players:
		if q.id == me or not q.alive:
			continue
		var d := at - Vector2(q.x, q.y)
		if d.length() < best:
			best = d.length()
			go += d.normalized() * (0.9 if best < 33000 else (-0.6 if best > 55000 else 0.0))
	for b in sim.pillars:                      # дуге нужно место
		var d := at - Vector2(b)
		if d.length() < 24000:
			go += d.normalized() * 0.8
	var m := 19000.0
	go.x += clampf((sim.x0 + m - at.x) / 5000, 0, 1) - clampf((at.x - sim.x1 + m) / 5000, 0, 1)
	go.y += clampf((sim.y0 + m - at.y) / 5000, 0, 1) - clampf((at.y - sim.y1 + m) / 5000, 0, 1)
	return go.limit_length(1.0)

func _seek(sim: Weight, p: Weight.Player, at: Vector2) -> Vector2:
	var best := 1e9
	var to := at
	for c in sim.cores:
		var k := Vector2(c.x, c.y) + Vector2(c.vx, c.vy) * 12.0
		var d := at.distance_to(k)
		if c.holder >= 0:
			if not thief or skill < 0.35:
				continue
			d += 30000
		elif c.live and c.owner != me:
			d += 25000
		for q in sim.players:                          # кто-то успеет раньше
			if q.id != me and q.alive and q.core < 0 and Vector2(q.x, q.y).distance_to(k) < d - 5000:
				d += 12000
		if d < best:
			best = d
			to = k
	if picks:
		for it: Dictionary in sim.items:
			if p.wave < sim.wave and sim.wants(p, it.kind):
				var s := Vector2(sim._spot(it.spot))
				var d := at.distance_to(s) - (22000 if it.kind == Weight.PLATE else 14000)
				if d < best:
					best = d
					to = s
	if best > 1e8:
		return Vector2.ZERO
	return (to - at).normalized() if to.distance_to(at) > 2500 else Vector2.ZERO

func _around(sim: Weight, p: Weight.Player, at: Vector2, go: Vector2) -> Vector2:
	if go == Vector2.ZERO:
		return go
	for b in sim.pillars:                      # обойти колонну боком
		var d := Vector2(b) - at
		if d.length() < 14000 and d.normalized().dot(go.normalized()) > 0.6:
			go = d.orthogonal().normalized() * (1.0 if d.orthogonal().dot(go) >= 0 else -1.0) * go.length()
	return go
