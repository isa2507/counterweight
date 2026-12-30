class_name WeightBot
extends RefCounted
## Бот выдаёт такой же ввод, как игрок: стик, бросок с прицелом, отбор, «К ядру», рывок. Целится с ошибкой, видит угрозу с задержкой.

const U := Weight.U
const W := Weight.W
const H := Weight.H
var me := 0
var skill := 0.6
var rng := RandomNumberGenerator.new()
var react := 20               # тиков до ответа на угрозу
var press := false
var aim := 0                  # куда сейчас повёрнут прицел
var miss := 0                 # ошибка этого броска
var sleep := 0                # пауза между бросками
var want := 1                 # до какой силы раскручивает
var job := -1                 # направление ящика, который решил сломать
var job_lv := 1               # какая сила для него нужна
var quick := 0                # идёт быстрый тап
var jump := false             # нажал «К ядру»
## Характер: у каждого соперника свой, сила при этом одна на всех (skill).
var greed := 1.0              # тянет к ящикам и усилениям
var rush := 1.0               # тянет к врагу
var gap := 0.0                # насколько дальше обычного держится, клеток
var load_ := [1.0, 1.0, 1.0]  # как часто выбирает силу 1, 2, 3
var brave_ := 0.0             # прибавка к решимости отбирать
var parry_ := 0.0             # и сбивать чужое ядро своим
var leaps := 0.25             # как часто летит к ядру; больше 3 - летит при любом случае
var yanks := 0.3              # как часто бьёт рывком; больше 3 - сам заходит так, чтобы враг оказался между ним и ядром
var hurry := 1.0              # усиленный жаром бросает чаще
var pause := 1.0              # передышка между бросками
var alarm := -99              # когда последний раз видел угрозу
var taps := false             # для замеров: бьёт только тапом
var pulls := true             # для замеров: подтягивается ли
var steady := 0               # сколько тиков враг уже на прицеле
var seen := {}
var thrown := 0               # сколько бросков уже сделал
var thrown_at := 0            # и когда был последний
var brave := {}               # решил ли отбирать это ядро
var parry := {}               # решил ли сбить его своим
var duck := {}                # решил ли уйти от него рывком
var dashes := true            # для замеров: рвётся ли
var parries := true           # для замеров: сбивает ли ядра
var dist := PackedInt32Array()
var from := PackedInt32Array()
var goal := -1
var plan := 0
var hot := {}                 # клетки, которые накроет взрыв
var side := 1
var picks := true             # для замеров: собирает ли усиления
var grabs := true
var calm := false             # разминка: бродит и не нападает
var tutor := false            # разминка: иногда бросает в игрока слабо, чтобы он учился отбору

func _init(id: int, s: int, k: float) -> void:
	me = id
	skill = k
	rng.seed = s
	react = int(lerpf(32, 10, k))
	side = 1 if rng.randf() < 0.5 else -1
	sleep = rng.randi_range(20, 60)
	_mood()

func _mood() -> void:
	want = 1 + rng.rand_weighted([1.0 * load_[0], 1.7 * load_[1], (0.5 + 1.2 * skill) * load_[2]])
	miss = int(rng.randfn(0.0, lerpf(200, 25, skill)))

func think(sim: Weight) -> Array:
	var p := sim.players[me]
	if not p.alive:
		return Weight.NONE
	sleep = maxi(0, sleep - 1)
	hurry = 100.0 / float(sim.rules.heat_up[p.up[Weight.HEAT]])
	plan -= 1
	var here := Weight.cell(p.x, p.y)
	if (plan <= 0 or here == goal) and sim.tick % 4 == me:      # тяжёлый расчёт в один кадр делает только один бот
		plan = 12
		_danger(sim)
		_flood(sim, here)
		goal = _spot(sim, p) if tutor else _choose(sim, p, here)
	var go := _follow(sim, p, here)
	if calm and not tutor:
		return [int(go.x * 45), int(go.y * 45), 0, -1, 0, 0, 0]
	if tutor:
		_lesson(sim, p)
		return [int(go.x * 60), int(go.y * 60), int(press), aim, 0, 0, 0]
	var foe := _nearest(sim, p)
	_hands(sim, p, foe)
	var grab := 0
	var dash := 0
	var c := _threat(sim, p)
	if c != null:
		alarm = sim.tick
		var away := Vector2(c.x - p.x, c.y - p.y)
		if brave.get(c.id, false) and p.core < 0 and p.grab_cd == 0:
			go = away.normalized() * 0.4                   # навстречу ядру
			var v := maxf(1.0, Vector2(c.vx, c.vy).length())
			if (away.length() - 8100) / v <= rng.randfn(2.0, lerpf(6.0, 1.6, skill)): grab = 1
		else:
			go = _aside(sim, p, c, Vector2(c.vx, c.vy))
			if parry.get(c.id, false) and c.state == Weight.FLY and _counter(sim, p, c): go = Vector2.ZERO
			elif c.hits() and duck.get(c.id, false) and (away.length() - 6600.0) / maxf(1.0, Vector2(c.vx, c.vy).length()) < 9.0: dash = 1
	elif p.forge == Weight.SPEED and foe != null and foe.safe < 4 and rng.randf() < 0.15 * skill + 0.03:      # Таран: влететь во врага
		var d := Vector2(foe.x - p.x, foe.y - p.y)
		if d.length() < 21000 and sim.can_dash(p):
			go = d.normalized()
			dash = 1
	if dash == 1:
		var way := _dive(sim, p, go) if dashes and sim.can_dash(p) else Vector2.ZERO
		if way == Vector2.ZERO: dash = 0
		else: go = way
	return [int(go.x * 100), int(go.y * 100), int(press), aim, grab, int(jump), dash]

## Летит в меня: сбить своим ядром. Слабое против сильного не поможет, тогда остаётся уходить.
func _counter(sim: Weight, p: Weight.Player, c: Weight.Core) -> bool:
	var own := sim.cores[me]
	if p.core == me:
		if own.wound >= sim.rules.wind and not sim.holds(sim.level(own.heat), c.power): return false
		press = own.wound < sim.rules.wind
	elif p.core < 0 and own.state == Weight.HOME and quick == 0 and not p.down and sim.holds(1, c.power): press = true
	else: return false
	aim = Weight.angle(c.x - p.x, c.y - p.y)
	return true

## Куда рвануть от ядра: вбок, но не на плиту, которая сейчас упадёт, и не в стену.
func _dive(sim: Weight, p: Weight.Player, way: Vector2) -> Vector2:
	var far := float(Weight.per(sim.rules.dash_v)) * int(sim.rules.dash)
	for turn_: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
		var w := way.rotated(turn_)
		var x := p.x + int(w.x * far)
		var y := p.y + int(w.y * far)
		if not sim._blocked(p.x + int(w.x * 5000), p.y + int(w.y * 5000)) and sim.inside(x, y) and not hot.has(Weight.cell(x, y)): return w
	return Vector2.ZERO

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
	for i: int in sim.grates:                      # пар: слабый замечает позже
		for ahead: int in [0, 25, 50, 70].slice(0, 2 + int(skill * 3)):
			if sim.vent(i, ahead).x > 1 and sim.cells[i] == Weight.FREE: hot[i] = true
	if sim.phase < Weight.PRESS.size() - 1 and sim.tick > int(sim.rules.press[sim.phase]) * 60 - int(lerpf(110, 172, skill)):      # плиты краснеют: слабый спохватится позже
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
			dist[j] = dist[i] + 1
			from[j] = i
			line.append(j)

func _choose(sim: Weight, p: Weight.Player, here: int) -> int:
	if hot.has(here):                              # уйти из-под взрыва
		var near := -1
		for i in dist.size():
			if dist[i] > 0 and not hot.has(i) and (near < 0 or dist[i] < dist[near]): near = i
		return near if near >= 0 else here
	if calm:                                       # бродит поодаль от игрока и не упирается, если путь занят
		if goal >= 0 and goal != here and dist[goal] > 0 and rng.randf() > 0.08: return goal
		var q := sim.players[0]
		var close := Vector2(p.x - q.x, p.y - q.y).length() < 25000
		if rng.randf() > (1.0 if close else 0.2): return here
		var to := rng.randi() % dist.size()
		var m := Weight.mid(to)
		return to if dist[to] > 0 and Vector2(m.x - q.x, m.y - q.y).length() > 40000 else here
	var best := -1e9
	var out := here
	var power: int = p.up[0] + p.up[1] + p.up[2]
	var core := sim.cores[me]
	var armed := (core.state == Weight.HOME or core.state == Weight.HOLD) and core.by == me
	var late_ := clampf(sim.tick / 7800.0, 0, 1)
	var foe := _nearest(sim, p)
	var fight := foe != null and Vector2(foe.x - p.x, foe.y - p.y).length() < 62000
	var weak := p.hp == 1 and not p.shield
	var war: float = clampf((sim.tick - int(sim.rules.gate)) / 600.0, 0, 1)      # стены открыты: дальше главное - драка
	var sly := yanks > 3.0 and foe != null and core.by == me and (core.state == Weight.FLY or core.state == Weight.LIE) and core.stuck == 0
	for it: Dictionary in sim.items:
		var i := Weight.cell(it.x, it.y)
		if picks and dist[i] >= 0 and sim.wants(p, it.kind):
			var v: float = (16.0 if it.kind == Weight.SHIELD or it.kind == Weight.PLATE else 12.0) + 4.0 * (greed - 1.0) - dist[i]
			if v > best:
				best = v
				out = i
	if p.throws != thrown:
		thrown = p.throws
		thrown_at = sim.tick
	var bored := sim.duel > 0 and foe != null and armed and sim.tick - maxi(thrown_at, sim.duel) > 240      # оба ждут за колонной: пора выходить
	for i in dist.size():
		if dist[i] < 0: continue
		var x := i % W
		var y := i / W
		var v := -1.0 * dist[i] + rng.randf() * 0.8
		if bored:
			v += 0.6 * dist[i]
			if not _sees(sim, Vector2(x + 0.5, y + 0.5), Vector2(foe.x, foe.y) / U): v -= 12.0
		if fight and i == here: v -= 3.0                   # в бою стоять нельзя
		if sim.grates.has(i): v -= 2.5
		if sly:                                              # враг между мной и моим ядром: рывок ударит в спину
			var s := Geometry2D.get_closest_point_to_segment(Vector2(foe.x, foe.y), Vector2(core.x, core.y), Vector2(x * U + U / 2, y * U + U / 2))
			if s.distance_to(Vector2(foe.x, foe.y)) < 6000: v += 6.0
		var crates := 0
		for d in Weight.DIRS:
			var k := sim.at(x + d.x, y + d.y)
			if k == Weight.CRATE or k == Weight.IRON: crates += 1
			elif k == Weight.CHEST: v += 5.0 * greed
			elif k == Weight.BOILER: v -= 0.6
		if armed: v += greed * (minf(crates, 2) * 2.6 + (0.5 if crates > 0 else 0.0)) * (1.0 - 0.6 * late_) * (1.0 - power / 14.0) * (1.0 - 0.55 * war)
		for q in sim.players:
			if q.id == me or not q.alive: continue
			var d := Vector2(x + 0.5 - q.x / 10000.0, y + 0.5 - q.y / 10000.0).length()
			var theirs := sim.level(sim.cores[q.core].heat) if q.core >= 0 else 0
			if not armed or (weak and theirs >= 2): v -= maxf(0, 5.0 - d) * 1.5          # без ядра в ближний бой не лезут
			else:                                           # держаться на расстоянии верного броска и давить слабых
				var need: float = (5.4 if weak else 4.6) - 1.4 * late_ + gap + 0.5 * p.up[Weight.CHAIN] + (0.8 if skill > 0.65 and theirs > 0 else 0.0)
				var pull: float = rush + 3.0 * war + 6.0 * late_ + 0.7 * power + (2.0 if q.hp < p.hp else 0.0) + (3.0 if sim.cores[q.id].by != q.id or not sim.cores[q.id].state in [Weight.HOME, Weight.HOLD] else 0.0)
				if sim.duel > 0: pull += 4.0
				v += pull * clampf(1.0 - absf(d - need) / 9.0, 0, 1)
		if v > best:
			best = v
			out = i
	return out

func _sees(sim: Weight, a: Vector2, b: Vector2) -> bool:
	var n := int(a.distance_to(b) * 2.0) + 1
	for k in range(1, n):
		var q := a.lerp(b, float(k) / n)
		if Weight.solid(sim.at(int(q.x), int(q.y))): return false
	return true

func _follow(sim: Weight, p: Weight.Player, here: int) -> Vector2:
	if goal < 0 or goal >= dist.size() or dist[goal] < 0:
		return Vector2.ZERO
	var i := goal
	while from[i] != here and i != here and dist[i] > 0: i = from[i]
	var m := Weight.mid(i)
	var d := Vector2(m.x - p.x, m.y - p.y)
	return d.normalized() if d.length() > 900 else Vector2.ZERO

## Бросок: выбрать цель, довести прицел, раскрутить до нужной силы, отпустить.
func _hands(sim: Weight, p: Weight.Player, foe: Weight.Player) -> void:
	var c := sim.cores[me]
	if quick > 0:                                      # быстрый тап: прицел ищет сама игра
		quick -= 1
		press = quick > 9
		aim = -1
		if quick == 0: aim = p.face
		return
	if p.core >= 0:
		jump = false
		press = true
		if aim < 0: aim = p.face
		var to := _target(sim, p)
		var turn := lerpf(70, 190, skill)                 # с какой скоростью ведёт прицел
		if to >= 0:
			var off := Weight.turn(to + miss - aim)
			aim = (aim + clampi(off, -int(turn), int(turn))) & (Weight.N - 1)
			steady = steady + 1 if absi(off) < 60 else 0
		elif job >= 0:
			var off := Weight.turn(job - aim)
			aim = (aim + clampi(off, -int(turn), int(turn))) & (Weight.N - 1)
			steady = 0
			if absi(off) < 20 and sim.cores[p.core].heat > 200 and sim.level(sim.cores[p.core].heat) >= job_lv: _loose()
			return
		else: steady = 0
		var lv := sim.level(sim.cores[p.core].heat)
		var prize := foe != null and sim.players.any(func(q): return q.id != me and q.alive and q.tied > 8 and q.safe == 0 and absi(Weight.turn(Weight.angle(q.x - p.x, q.y - p.y) - aim)) < 160)
		var close := foe != null and sim.near(p, foe.x, foe.y, 24000)
		# опытный бросает наверняка: вблизи или когда соперник занят и не увернётся, иначе держит и пугает
		var sure: bool = skill < 0.65 or foe == null or sim.near(p, foe.x, foe.y, 30000) or foe.core >= 0 or foe.tied > 0 or foe.open > 0 or foe.kx != 0 or sim.cores[p.core].over > 50
		if steady > react / 3 and ((lv >= want and sure) or p.core != me or (close and lv >= 2 and load_[2] < 3.0) or (foe != null and foe.hp <= lv + (int(sim.rules.pay) if foe.tied > 20 else 0) and not foe.shield)): _loose()
		elif to >= 0 and prize and steady > 1 and sim.cores[p.core].wound >= sim.rules.wind: _loose()      # враг пойман на промахе: бить, не дожидаясь силы
		elif to < 0 and lv == 3 and sim.cores[p.core].over > 60:      # цели нет: опытный гасит ядро, новичок бросает в пустоту и платит
			_loose()
			if rng.randf() < skill: aim = Weight.CANCEL
		return
	press = false
	jump = pulls and p.pull_cd == 0 and _leap(sim, p, c, foe)
	if jump:
		sleep = 0
		return
	if p.hook or p.pull > 0: return
	if c.warm > 0 and foe != null and sim.near(p, foe.x, foe.y, 60000):      # прилетел с горячим ядром: бить сразу
		press = true
		aim = Weight.angle(foe.x - p.x, foe.y - p.y)
		want = c.warm_lv
		return
	if (c.state == Weight.LIE or c.state == Weight.FLY) and c.by == me and c.stuck == 0 and skill >= 0.35:
		for q in sim.players:                              # враг между мной и ядром: рывок ударит в спину
			if q.id == me or not q.alive or q.safe > 0: continue
			var s := Geometry2D.get_closest_point_to_segment(Vector2(q.x, q.y), Vector2(c.x, c.y), Vector2(p.x, p.y))
			if s.distance_to(Vector2(q.x, q.y)) < 5500 and rng.randf() < 0.12 * skill * yanks:
				press = true
				sleep = 12
				return
	if c.state == Weight.HOME and c.by == me and rng.randf() < 0.25 * skill:      # кого-то держит цепь после промаха: миг для удара
		for q in sim.players:
			if q.id != me and q.alive and q.tied > 24 and q.safe == 0 and sim.near(p, q.x, q.y, sim.reach(p)) and _line(sim, p, Weight.angle(q.x - p.x, q.y - p.y), 1, Vector2(q.x, q.y)):
				job = -1
				_start(p, q)
				return
	if sleep > 0: return
	match c.state:
		Weight.HOME:
			if foe != null and (taps or (skill < 0.4 and load_[0] >= 1.0 and rng.randf() < 0.05)) and sim.near(p, foe.x, foe.y, 36000) and _target(sim, p) >= 0:
				quick = 14
				press = true
				aim = -1
				sleep = rng.randi_range(50, 110)
				return
			if taps and foe != null and sim.near(p, foe.x, foe.y, 45000): return
			if foe != null and sim.near(p, foe.x, foe.y, sim.reach(p) + 9000) and _target(sim, p) >= 0:
				job = -1
				_start(p, foe)
				return
			if rng.randf() < (0.025 if foe == null or not sim.near(p, foe.x, foe.y, 55000) else 0.010): job = _crate(sim, p, foe)      # ящики бьёт не подряд, а с передышкой
			else: job = -1
			if job >= 0:
				press = true
				aim = p.face

## Лететь ли по цепи к ядру: уйти от удара, догнать безоружного, ворваться с горячим ядром.
func _leap(sim: Weight, p: Weight.Player, c: Weight.Core, foe: Weight.Player) -> bool:
	if c.state != Weight.LIE and c.state != Weight.FLY: return false
	var scared := sim.tick - alarm < 10 or hot.has(Weight.cell(p.x, p.y))
	if rng.randf() > (0.5 if scared else 0.10) * skill * leaps or not sim.can_pull(p): return false
	if hot.has(Weight.cell(c.x, c.y)): return false
	if scared: return true
	if foe == null: return false
	var far := Vector2(foe.x - c.x, foe.y - c.y).length()
	var bare := sim.cores[foe.id].by != foe.id or not sim.cores[foe.id].state in [Weight.HOME, Weight.HOLD]
	return far < (70000 if leaps > 3.0 else 48000) and (bare or p.hp > foe.hp or p.hp == 3 or leaps > 3.0) and foe.safe < 40

func _start(p: Weight.Player, foe: Weight.Player) -> void:
	press = true
	aim = Weight.angle(foe.x - p.x, foe.y - p.y)
	steady = 0

func _loose() -> void:
	press = false
	job = -1
	steady = 0
	sleep = int(rng.randi_range(40, int(lerpf(150, 70, skill))) * pause * hurry)
	_mood()

## Угол на лучшую цель с упреждением или -1. Считается не каждый тик.
var _to := -1
var _at := -99
func _target(sim: Weight, p: Weight.Player) -> int:
	if sim.tick - _at < 4: return _to
	_at = sim.tick
	_to = -1
	var lv := sim.level(sim.cores[p.core].heat) if p.core >= 0 else 2
	var v := float(Weight.per(sim.rules.fly[lv - 1]))
	var best := 1e18
	for q in sim.players:
		if q.id == me or not q.alive or q.safe > 40: continue
		var d := Vector2(q.x - p.x, q.y - p.y)
		var worth := d.length() * (1.0 + 0.4 * q.hp) * (0.5 if q.tied > 15 else 1.0)      # пойманный на промахе - лучшая цель
		if skill > 0.65 and (q.core >= 0 or sim.cores[q.id].state != Weight.HOME): worth *= 0.7      # занятый хуже уворачивается
		if d.length() > sim.reach(p) + 6000 or worth > best: continue
		var t := d.length() / v
		var lead := d + Vector2(q.vx, q.vy) * t * clampf(skill * 1.15, 0, 1)
		var a := Weight.angle(int(lead.x), int(lead.y))
		if not _line(sim, p, a, lv, Vector2(p.x, p.y) + lead): continue
		best = worth
		_to = a
	if _to < 0 and sim.cells.has(Weight.POST): _to = _bank(sim, p, lv)
	return _to

## Прямой дороги нет: попасть от швартовой тумбы. Считается редко, это дорого; слабый бот тумбы не замечает.
var _way := -1
var _way_at := -99
func _bank(sim: Weight, p: Weight.Player, lv: int) -> int:
	if sim.tick - _way_at < 24 or sim.tick % 4 != me: return _way
	_way_at = sim.tick
	_way = -1
	if rng.randf() > skill: return -1
	for i in sim.cells.size():
		if sim.cells[i] != Weight.POST: continue
		var m := Weight.mid(i)
		var d := Vector2(m.x - p.x, m.y - p.y)
		if d.length() > sim.reach(p): continue
		for off: float in [-2600.0, 0.0, 2600.0]:
			var to := d + d.normalized().orthogonal() * off
			var a := Weight.angle(int(to.x), int(to.y))
			var pts: PackedVector2Array = sim.lane(p, a, lv).pts
			for q in sim.players:
				if q.id == me or not q.alive or q.safe > 40: continue
				for k in range(1, pts.size() - 1):
					if Geometry2D.get_closest_point_to_segment(Vector2(q.x, q.y), pts[k], pts[k + 1]).distance_to(Vector2(q.x, q.y)) < 5000:
						_way = a
						return a
	return -1

func _line(sim: Weight, p: Weight.Player, a: int, power: int, to: Vector2) -> bool:
	var way := sim.lane(p, a, power)
	if sim.mark(p, power) == Weight.HEAT and way.pts[way.pts.size() - 1].distance_to(to) < sim.rules.burst: return true      # заденет взрывом
	for k in way.pts.size() - 1:
		if Geometry2D.get_closest_point_to_segment(to, way.pts[k], way.pts[k + 1]).distance_to(to) < 5000: return true
	return false

## Ближайший ящик по четырём сторонам, до которого стоит бросить.
func _crate(sim: Weight, p: Weight.Player, foe: Weight.Player) -> int:
	if foe != null and sim.near(p, foe.x, foe.y, 30000) and rng.randf() < 0.9: return -1
	var out := -1
	var best := 99
	for n in 4:
		var d: Vector2i = Weight.DIRS[n]
		for k in range(1, 5):
			var x := p.x / U + d.x * k
			var y := p.y / U + d.y * k
			var what := sim.at(x, y)
			if what == Weight.FREE: continue
			if what == Weight.CHEST: best = -1
			elif what == Weight.BOILER and k == 4 and rng.randf() < 0.02: best = 0
			elif (what != Weight.CRATE and what != Weight.IRON) or k >= best: break
			else: best = k
			job_lv = 2 if what == Weight.CHEST or what == Weight.IRON and rng.randf() < 0.4 + skill * 0.6 else 1
			out = [0, 2048, 1024, 3072][n]
			break
	return out

## Чужое ядро, которое уже летит в меня и которое я успел заметить.
func _threat(sim: Weight, p: Weight.Player) -> Weight.Core:
	for c in sim.cores:
		if not c.hits() or c.by == me:
			seen.erase(c.id)
			brave.erase(c.id)
			parry.erase(c.id)
			duck.erase(c.id)
			continue
		var d := Vector2(p.x - c.x, p.y - c.y)
		var v := Vector2(c.vx, c.vy)
		if v.length_squared() < 1.0: continue
		var t := d.dot(v) / v.length_squared()
		if t < 0 or t > lerpf(50, 80, skill) or (d - v * t).length() > 8000: continue
		if not seen.has(c.id):
			seen[c.id] = sim.tick
			parry[c.id] = parries and rng.randf() < (0.45 if skill < 0.65 else (0.75 if p.core == me else 0.45)) * skill + parry_      # с ядром в руках уйти трудно: опытный отбивает
			duck[c.id] = rng.randf() < 0.15 + 0.6 * skill
			brave[c.id] = grabs and rng.randf() < lerpf(-0.25, 0.20, skill) + brave_
		if sim.tick - seen[c.id] >= react: return c
	for q in sim.players:                          # чужой прицел лёг на меня: уйти с линии
		if q.id == me or not q.alive or q.core < 0: continue
		var c := sim.cores[q.core]
		var d := Vector2(p.x - q.x, p.y - q.y)
		if d.length() > 50000 or absi(Weight.turn(Weight.angle(int(d.x), int(d.y)) - q.way())) > 110:
			seen.erase(10 + q.id)
			continue
		if not seen.has(10 + q.id): seen[10 + q.id] = sim.tick
		if sim.tick - seen[10 + q.id] >= react * 2 and rng.randf() < skill:
			return c
	return null

## Шаг вбок с линии удара туда, где есть место.
func _aside(sim: Weight, p: Weight.Player, c: Weight.Core, v: Vector2) -> Vector2:
	var d := Vector2(p.x - c.x, p.y - c.y)
	if v.length() < 1.0: v = d
	if skill > 0.65:                                 # опытный смотрит, где за шаг-другой уйдёт дальше всего от линии удара
		var n := v.orthogonal().normalized()
		var best := -1.0
		var out := Vector2.ZERO
		for k in 8:
			var w := Vector2.from_angle(k * PI / 4)
			var q := Vector2(p.x, p.y)
			for s in 4:
				var r := q + w * 2600.0
				if sim._blocked(int(r.x), int(r.y)): break
				q = r
			var far := absf((q - Vector2(c.x, c.y)).dot(n))
			if far > best:
				best = far
				out = w
		return out
	var off := d - v * d.dot(v) / maxf(1.0, v.length_squared())
	var way := off.normalized() if off.length() > 500 else (v.orthogonal() * side).normalized()
	for w: Vector2 in [way, -way]:
		if not sim._blocked(p.x + int(w.x * 2600), p.y) and not sim._blocked(p.x, p.y + int(w.y * 2600)): return w
	return way

## Учебный соперник встаёт в четырёх клетках напротив игрока, чтобы между ними было чисто.
func _spot(sim: Weight, p: Weight.Player) -> int:
	var q := sim.players[0]
	var best := 1e9
	var out := -1
	for i in dist.size():
		if dist[i] < 0: continue
		var m := Weight.mid(i)
		var d := Vector2(q.x - m.x, q.y - m.y)
		var way := sim.path(m.x, m.y, Weight.angle(int(d.x), int(d.y)), 1, int(d.length()))
		var v := absf(d.length() / U - 4.0) * 3.0 + dist[i] * 0.5 + (0.0 if way.pts.size() == 2 and way.crates.is_empty() and way.pts[1].distance_to(Vector2(q.x, q.y)) < 3000 else 60.0)
		if v < best:
			best = v
			out = i
	return out

## Учебный соперник: раз в несколько секунд медленно бросает в игрока.
func _lesson(sim: Weight, p: Weight.Player) -> void:
	var q := sim.players[0]
	var d := Vector2(q.x - p.x, q.y - p.y)
	if p.core >= 0:
		press = true
		aim = Weight.angle(int(d.x), int(d.y))
		steady += 1
		if steady > 50:
			press = false
			steady = 0
			sleep = 60
	else:
		press = sleep == 0 and sim.cores[me].state == Weight.HOME and d.length() > 25000 and d.length() < 45000 and _line(sim, p, Weight.angle(int(d.x), int(d.y)), 1, Vector2(q.x, q.y))
		steady = 0
