extends SceneTree
## Проверка правил «Противовеса»: godot --headless -s tests/weight_rules.gd
var bad := 0
const STAY := [Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO]

func ok(name: String, yes: bool, info = "") -> void:
	if not yes: bad += 1
	print("  да " if yes else "НЕТ  ", name, "" if yes else "  <- %s" % [info])

## Пустое поле: бойцы по углам, ядра убраны в дальний ряд и стоят.
func clear(change := {}) -> Weight:
	var s := Weight.new(change.merged({"items": false}))
	for i in 4: s.cores[i].x = 60000 + i * 10000; s.cores[i].y = 86000
	return s

func put(s: Weight, i: int, x: float, y: float) -> void:
	s.players[i].x = int(x * 10000); s.players[i].y = int(y * 10000)

func shot(s: Weight, i: int, x: float, y: float, vx: int, vy: int, owner: int, heat: int) -> Weight.Core:
	var c := s.cores[i]
	c.x = int(x * 10000); c.y = int(y * 10000); c.vx = vx; c.vy = vy; c.owner = owner; c.heat = heat; c.live = true
	return c

func run(s: Weight, n: int, inp := STAY) -> Array:
	var all := []
	for t in n:
		s.step(inp)
		all += s.events.duplicate()
	return all

func has(ev: Array, e: String) -> int: return ev.filter(func(v): return v.e == e).size()

func _init() -> void:
	var worst := 0.0
	for i in 720:
		var a := i * TAU / 720
		var d := absf(angle_difference(Weight.angle(int(cos(a) * 1e6), int(sin(a) * 1e6)) * TAU / Weight.N, a))
		worst = maxf(worst, d)
	ok("угол по таблице точнее 0,1 градуса", worst < deg_to_rad(0.1), rad_to_deg(worst))

	# захват, накал, бросок
	var s := clear()
	put(s, 0, 7.5, 4.5); s.cores[0].x = 90000; s.cores[0].y = 45000
	var hold := [Vector3i(0, 0, 1), Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO]
	run(s, 60, hold)
	ok("тёмное ядро взято на дугу", s.players[0].core == 0 and s.cores[0].taut and s.cores[0].owner == 0)
	var h := s.cores[0].heat
	run(s, 60, hold)
	ok("на дуге ядро раскаляется", s.cores[0].heat > h + 300, [h, s.cores[0].heat])
	var c := s.cores[0]
	var way := s.line(c.x, c.y, s.tangent(c), 60000, 1)
	run(s, 1)
	ok("отпустил - полетело по касательной", s.players[0].core == -1 and c.live and s.players[0].throws == 1)
	var off := 0.0
	for t in 25:
		s.step(STAY)
		var best := 1e9
		for k in way.size() - 1: best = minf(best, Geometry2D.get_closest_point_to_segment(Vector2(c.x, c.y), way[k], way[k + 1]).distance_to(Vector2(c.x, c.y)))
		if s.events.is_empty(): off = maxf(off, best)
	ok("летит ровно по показанной линии", off < 900, off)
	s = clear()
	put(s, 0, 7.5, 4.5); s.cores[0].x = 90000; s.cores[0].y = 45000
	ok("передержал - ядро срывается само", run(s, 700, hold).any(func(e): return e.e == "throw" and e.slip))

	# чужой бросок: прямо в тело не поймать, мимо - можно
	s = clear()
	put(s, 0, 7.5, 4.5); put(s, 1, 1, 8)
	shot(s, 0, 11.5, 4.5, -1300, 0, 1, 1000)
	ok("летящее точно в тебя захват не спасает", has(run(s, 40, hold), "hit") == 1 and s.players[0].hp == s.rules.hp - 1, s.players[0].hp)
	s = clear()
	put(s, 0, 7.5, 4.5); put(s, 1, 1, 8)
	c = shot(s, 0, 11.5, 3.1, -1300, 0, 1, 1000)
	run(s, 14)
	run(s, 26, hold)
	ok("летящее мимо поймано с накалом", c.owner == 0 and c.taut and c.heat >= 900, [c.owner, c.taut, c.heat])
	s = clear()
	put(s, 0, 7.5, 4.5); put(s, 1, 1, 8)
	shot(s, 0, 11.5, 3.1, -1300, 0, 1, 1000)
	run(s, 27)
	ok("захват в последний миг - точный", has(run(s, 12, hold), "perfect") == 1)

	# кража
	s = clear()
	put(s, 0, 6, 4.5); put(s, 1, 9, 4.5); s.cores[0].x = 70000; s.cores[0].y = 45000
	run(s, 40, hold)
	var both := [Vector3i(0, 0, 1), Vector3i(0, 0, 0), Vector3i.ZERO, Vector3i.ZERO]
	var got := false
	for t in 200:
		both[1].z = 1 if t % 40 > 5 else 0
		s.step(both)
		if has(s.events, "steal"): got = true; break
	ok("ядро крадут с чужой дуги", got and s.cores[0].holder == 1 and s.players[0].core == -1)

	# урон
	s = clear()
	put(s, 0, 7.5, 4.5)
	shot(s, 0, 11.5, 4.5, -1300, 0, 1, 2500)
	run(s, 40)
	ok("раскалённое снимает две пластины", s.players[0].hp == s.rules.hp - 2)
	ok("после удара ядро гаснет", not s.cores[0].live)
	shot(s, 1, 9.0, 4.5, -1300, 0, 1, 1000)
	var hp := s.players[0].hp
	run(s, 6)
	ok("сразу после удара боец неуязвим", s.players[0].hp == hp)
	s = clear()
	put(s, 0, 7.5, 4.5)
	shot(s, 0, 11.5, 4.5, -1300, 0, 0, 1000)
	run(s, 40)
	ok("своё ядро не ранит", s.players[0].hp == s.rules.hp)
	s = clear()
	put(s, 0, 7.5, 4.5)
	c = s.cores[0]; c.x = 115000; c.y = 45000; c.vx = -400
	run(s, 120)
	ok("тёмное ядро не ранит", s.players[0].hp == s.rules.hp)

	# отскоки и сшибки
	s = clear()
	put(s, 1, 1, 8)
	c = shot(s, 0, 12, 4.5, 1300, 0, 0, 2000)
	var ev := run(s, 300)
	ok("третий отскок гасит ядро", has(ev, "cool") == 1 and not c.live, ev.map(func(e): return e.e))
	s = clear()
	shot(s, 0, 6, 4.5, 1300, 0, 0, 1500)
	c = s.cores[1]; c.x = 80000; c.y = 45000
	run(s, 20)
	ok("удар ядром по тёмному передаёт ход", c.live and c.owner == 0 and not s.cores[0].live and c.vx > 1000, [c.live, c.vx])
	s = clear()
	var a := shot(s, 0, 5, 4.5, 1300, 0, 0, 1000)
	var b := shot(s, 1, 10, 4.5, -1300, 0, 1, 1000)
	run(s, 24)
	ok("два живых разлетаются", a.vx < 0 and b.vx > 0 and a.live and b.live, [a.vx, b.vx])

	# колонна
	s = clear()
	put(s, 0, 6.2, 2.0)
	ev = run(s, 12, [Vector3i(0, 100, 1), Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO])
	ok("у колонны по дуге идёт сам боец", has(ev, "hook") == 1 and s.players[0].pillar == 0)
	var from := Vector2(s.players[0].x, s.players[0].y)
	run(s, 25)
	ok("отпустил - вылетел рывком", from.distance_to(Vector2(s.players[0].x, s.players[0].y)) > 9000)

	# усиления: одно в руки за волну, предел два уровня, починка не выше полной брони
	s = Weight.new({"wave0": 5, "wave": 50})
	var peak := [0, 0]
	for t in 1200:
		for i in 4:
			var p := s.players[i]
			var before: int = p.wave
			for it: Dictionary in s.items:
				if s.wants(p, it.kind) and p.wave < s.wave:
					var at := s._spot(it.spot); p.x = at.x; p.y = at.y; break
		s.step(STAY)
		var per := [0, 0, 0, 0]
		for e in s.events: if e.e == "pick": per[e.p] += 1
		if per.max() > 1: bad += 1
		for p in s.players: peak = [maxi(peak[0], p.up[0]), maxi(peak[1], p.up[1])]; if p.hp > s.rules.hp: bad += 1
	ok("усиления ограничены двумя уровнями", peak == [2, 2], peak)

	# борта и конец
	s = clear({"press": [4, 6, 8, 10]})
	run(s, 11 * 60)
	ok("борта сходятся до 7 на 5", s.x0 == 40000 and s.y0 == 20000 and s.final())
	var inside := true
	for p in s.players: if p.alive and (p.x < s.x0 or p.x > s.x1 or p.y < s.y0 or p.y > s.y1): inside = false
	for k in s.cores: if k.x < s.x0 or k.x > s.x1 or k.y < s.y0 or k.y > s.y1: inside = false
	ok("бойцы и ядра остаются внутри", inside)

	# одинаковый ввод - одинаковый матч; никто не застрял в колонне
	var marks := []
	var stuck := 0
	for turn in 2:
		var z := Weight.new()
		var bots := []
		for i in 4: bots.append(WeightBot.new(i, 77 + i, 0.6))
		var sum := 0
		while not z.over:
			z.step(bots.map(func(v): return v.think(z)))
			for k in z.cores:
				sum = hash([sum, k.x, k.y, k.heat])
				for q in z.pillars: if absi(k.x - q.x) < Weight.BOX and absi(k.y - q.y) < Weight.BOX: stuck += 1
		marks.append([sum, z.tick, z.winner])
	ok("матч повторяется до последнего числа", marks[0] == marks[1], marks)
	ok("ядра не заходят внутрь колонн", stuck == 0, stuck)
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit(mini(bad, 1))
