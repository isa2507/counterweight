extends SceneTree
## Проверка правил «Противовеса»: godot --headless -s tests/weight_rules.gd
var bad := 0
const STAY := [Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO]
const HOLD := [Vector3i(0, 0, 1), Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO]

func ok(name: String, yes: bool, info = "") -> void:
	if not yes: bad += 1
	print("  да " if yes else "НЕТ  ", name, "" if yes else "  <- %s" % [info])

## Пустое поле: бойцы по углам, без ящиков и подвоза.
func clear(change := {}) -> Weight:
	return Weight.new(change.merged({"items": false, "blocks": false}))

func put(s: Weight, i: int, x: float, y: float) -> void:
	s.players[i].x = int(x * 10000); s.players[i].y = int(y * 10000)
	s.cores[i].x = s.players[i].x + 4000; s.cores[i].y = s.players[i].y

func shot(s: Weight, i: int, x: float, y: float, vx: int, vy: int, heat: int) -> Weight.Core:
	var c := s.cores[i]
	c.x = int(x * 10000); c.y = int(y * 10000); c.vx = vx; c.vy = vy; c.heat = heat; c.state = Weight.FLY; c.left = 90000; c.by = i
	return c

func spin(s: Weight, i: int, ang: float, r: int, heat: int) -> Weight.Core:
	var c := s.cores[i]
	var p := s.players[i]
	c.state = Weight.SPIN; c.by = i; c.ang = int(ang * Weight.N / TAU) & (Weight.N - 1); c.r = r; c.heat = heat; c.spun = 60; c.dir = 1
	c.x = p.x + Weight.co(c.ang) * r / Weight.ONE; c.y = p.y + Weight.si(c.ang) * r / Weight.ONE
	p.core = i; p.down = true
	return c

func run(s: Weight, n: int, inp := STAY) -> Array:
	var all := []
	for t in n:
		s.step(inp)
		all += s.events.duplicate()
	return all

func has(ev: Array, e: String) -> int: return ev.filter(func(v): return v.e == e).size()
func block(s: Weight, x: int, y: int, k: int) -> int:
	s.cells[y * 15 + x] = k
	return y * 15 + x

func _init() -> void:
	var worst := 0.0
	for i in 720:
		var a := i * TAU / 720
		worst = maxf(worst, absf(angle_difference(Weight.angle(int(cos(a) * 1e6), int(sin(a) * 1e6)) * TAU / Weight.N, a)))
	ok("угол по таблице точнее 0,1 градуса", worst < deg_to_rad(0.1), rad_to_deg(worst))

	# раскрутка, бросок, возврат
	var s := clear()
	put(s, 0, 7.5, 4.5)
	var c := s.cores[0]
	run(s, 60, HOLD)
	ok("зажал - своё ядро пошло по дуге и греется", c.state == Weight.SPIN and c.heat > 500, [c.state, c.heat])
	run(s, 230, HOLD)
	ok("раскаляется добела", c.heat >= s.rules.white, c.heat)
	ok("передержал - срывается само", has(run(s, 60 + s.rules.over, HOLD), "throw") == 1)
	s = clear()
	put(s, 0, 7.5, 4.5)
	c = s.cores[0]
	run(s, 90, HOLD)
	s.step(HOLD)
	var way: PackedVector2Array = []
	for t in 1:
		var p := s.players[0]
		way = s.path(c.x, c.y, s.aim(p, c).x, c.heat, s.reach(p)).pts
	var off := 0.0
	run(s, 1)
	ok("отпустил - полетело", s.players[0].core == -1 and c.state == Weight.FLY)
	while c.state == Weight.FLY:
		s.step(STAY)
		var best := 1e9
		for k in way.size() - 1: best = minf(best, Geometry2D.get_closest_point_to_segment(Vector2(c.x, c.y), way[k], way[k + 1]).distance_to(Vector2(c.x, c.y)))
		if s.events.is_empty(): off = maxf(off, best)
	ok("летит ровно по показанной линии", off < 900, off)
	ok("долетело на длину цепи и легло там, где показано", c.state == Weight.LIE and Vector2(c.x, c.y).distance_to(way[way.size() - 1]) < 900, [c.state, Vector2(c.x, c.y).distance_to(way[way.size() - 1])])
	put(s, 1, 7.5, 4.5)
	var mid := (Vector2(s.players[0].x, s.players[0].y) + Vector2(c.x, c.y)) / 2
	s.players[1].x = int(mid.x); s.players[1].y = int(mid.y)
	var ev := run(s, 60, HOLD)
	ok("рывок назад бьёт того, кто стоит между", has(ev, "back") == 1 and ev.any(func(e): return e.e == "hit" and e.how == "back" and e.p == 1 and e.dmg == 1))
	ok("держал кнопку - ядро с лёту снова на дуге", c.state == Weight.SPIN and c.heat >= s.rules.carry_heat, [c.state, c.heat])
	s = clear()
	put(s, 0, 7.5, 4.5)
	run(s, 6, [Vector3i(0, 100, 1), Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO])
	ev = run(s, 1, [Vector3i(0, 100, 0), Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO])
	ok("короткое нажатие - тычок туда, куда смотришь", ev.any(func(e): return e.e == "throw" and e.poke) and s.cores[0].vy > 0 and absi(s.cores[0].vx) < 60, [s.cores[0].vx, s.cores[0].vy])
	s = clear()
	put(s, 0, 0.5, 0.5)
	c = s.cores[0]
	var turn := 0
	var was := c.ang
	for t in 90:
		s.step(HOLD)
		if c.state == Weight.SPIN: turn += absi(Weight.turn(c.ang - was)); was = c.ang
	ok("в углу у стены ядро не застревает", turn > Weight.N and c.heat > 800, [turn, c.heat])

	# урон
	for q: Array in [[500, 1], [1500, 2], [2700, 9]]:
		s = clear()
		put(s, 0, 7.5, 4.5); put(s, 1, 1, 8)
		shot(s, 1, 11.5, 4.5, -1300, 0, q[0])
		run(s, 40)
		ok("бросок с накалом %d снимает %s" % [q[0], "всё" if q[1] == 9 else str(q[1])], s.players[0].hp == maxi(0, s.rules.hp - q[1]), s.players[0].hp)
	ok("добела - насмерть", not s.players[0].alive)
	s = clear()
	put(s, 0, 7.5, 4.5); put(s, 1, 1, 8); s.players[0].shield = true
	shot(s, 1, 11.5, 4.5, -1300, 0, 2900)
	ev = run(s, 40)
	ok("щит держит даже смертельный удар и пропадает", has(ev, "block") == 1 and s.players[0].hp == s.rules.hp and not s.players[0].shield)
	s = clear()
	put(s, 0, 7.5, 4.5); put(s, 1, 9.0, 4.5)
	spin(s, 1, PI * 0.8, 13000, 300)
	run(s, 20, [Vector3i.ZERO, Vector3i(0, 0, 1), Vector3i.ZERO, Vector3i.ZERO])
	ok("холодная дуга не ранит", s.players[0].hp == s.rules.hp)
	spin(s, 1, PI * 0.8, 13000, 1500)
	run(s, 20, [Vector3i.ZERO, Vector3i(0, 0, 1), Vector3i.ZERO, Vector3i.ZERO])
	ok("тёплая дуга снимает одно деление", s.players[0].hp == s.rules.hp - 1, s.players[0].hp)
	s = clear()
	put(s, 0, 7.5, 4.5)
	shot(s, 0, 11.5, 4.5, -1300, 0, 1500)
	run(s, 40)
	ok("своё ядро не ранит", s.players[0].hp == s.rules.hp)

	# сшибка и перехват
	s = clear()
	put(s, 0, 6.0, 4.5); put(s, 1, 9.0, 4.5)
	spin(s, 0, -0.3, 13500, 2200); spin(s, 1, PI - 0.3, 13500, 700)
	ev = run(s, 20, [Vector3i(0, 0, 1), Vector3i(0, 0, 1), Vector3i.ZERO, Vector3i.ZERO])
	ok("горячее ядро срывает холодное с цепи", has(ev, "snap") == 1 and s.cores[1].state == Weight.LOOSE and s.players[1].core == -1 and s.players[0].core == 0, [has(ev, "snap"), s.cores[1].state])
	ev = run(s, s.rules.forge + 5)
	ok("сорванная цепь скуётся сама", s.cores[1].state != Weight.LOOSE and has(ev, "forge") >= 1, s.cores[1].state)
	s = clear()
	put(s, 0, 6.0, 4.5); put(s, 1, 9.0, 4.5)
	spin(s, 0, -0.3, 13500, 1500); spin(s, 1, PI - 0.3, 13500, 1500)
	ev = run(s, 20, [Vector3i(0, 0, 1), Vector3i(0, 0, 1), Vector3i.ZERO, Vector3i.ZERO])
	ok("равные ядра отскакивают, цепи целы", has(ev, "clash") >= 1 and has(ev, "snap") == 0 and s.players[0].core == 0 and s.players[1].core == 1, [has(ev, "clash"), has(ev, "snap")])
	s = clear()
	put(s, 0, 7.5, 4.5); put(s, 1, 1, 8)
	c = shot(s, 1, 11.5, 4.5, -1300, 0, 1600)
	run(s, 20)
	ev = run(s, 12, HOLD)
	ok("нажал ровно в миг пролёта - чужое ядро твоё", has(ev, "perfect") == 1 and c.by == 0 and s.players[0].core == 1 and s.players[0].hp == s.rules.hp, [has(ev, "perfect"), s.players[0].hp])
	ev = run(s, 1)
	put(s, 1, 14, 8)
	s.cores[1].by = 0
	while c.state == Weight.FLY: run(s, 1)
	ok("после броска перехваченное возвращается к хозяину", c.by == 1 and c.state == Weight.LOOSE, [c.by, c.state])
	s = clear()
	put(s, 0, 7.5, 4.5); put(s, 1, 1, 8)
	shot(s, 1, 11.5, 4.5, -1300, 0, 1600)
	run(s, 6)
	ev = run(s, 40, HOLD)
	ok("нажал рано - перехвата нет", has(ev, "perfect") == 0)

	# ящики и котлы
	s = clear()
	put(s, 0, 4.5, 4.5); put(s, 1, 14, 8)
	for x in [7, 8, 9]: block(s, x, 4, Weight.CRATE)
	c = shot(s, 0, 5.2, 4.5, 1300, 0, 2400)
	ev = run(s, 60)
	ok("бросок ломает по ящику за виток накала", has(ev, "break") == 2 and s.cells[4 * 15 + 9] != Weight.FREE, has(ev, "break"))
	s = clear()
	put(s, 0, 4.5, 4.5)
	block(s, 5, 4, Weight.CRATE)
	ev = run(s, 90, HOLD)
	ok("дуга ломает ящик, только когда прогреется", has(ev, "scrape") >= 1 and has(ev, "break") == 0, [has(ev, "scrape"), has(ev, "break")])
	ok("прогрелась - сломала", has(run(s, 80, HOLD), "break") == 1)
	s = clear({"items": true})
	s.loot[4 * 15 + 5] = Weight.HEAT
	block(s, 5, 4, Weight.CRATE); s._break(4 * 15 + 5, 0)
	put(s, 0, 5.5, 4.5)
	run(s, 2)
	ok("усиление выпадает из ящика и подбирается", s.players[0].up[Weight.HEAT] == 1 and s.items.is_empty())
	s = clear()
	put(s, 0, 9.5, 2.5); put(s, 1, 1, 8)
	var i1 := block(s, 4, 2, Weight.BOILER); block(s, 7, 2, Weight.BOILER)
	s._light(i1, s.rules.fuse, 1)
	ev = run(s, 90)
	ok("котёл поджигает соседний, цепь достаёт врага", has(ev, "blast") == 2 and s.players[0].hp == s.rules.hp - 2 and s.players[1].blasts == 1, [has(ev, "blast"), s.players[0].hp])
	s = clear()
	put(s, 0, 9.5, 2.5)
	i1 = block(s, 7, 2, Weight.BOILER); block(s, 8, 2, Weight.PILLAR)
	s._light(i1, 5, 1)
	run(s, 30)
	ok("за колонной взрыв не достаёт", s.players[0].hp == s.rules.hp)

	# прижатое к колонне ядро не пролетает сквозь неё
	var through := 0
	for deg in range(0, 360, 5):
		s = clear()
		put(s, 0, 7.5, 4.5); put(s, 1, 1, 8)
		block(s, 9, 4, Weight.PILLAR)
		var g := deg * TAU / 360
		c = shot(s, 0, 8.72, 4.4, int(cos(g) * 1300), int(sin(g) * 1300), 1500)
		for t in 40:
			s.step(STAY)
			if s.at(c.x / 10000, c.y / 10000) == Weight.PILLAR: through += 1
	ok("сквозь колонну не пролетает и вплотную", through == 0, through)

	# проклятие
	s = clear()
	put(s, 0, 7.5, 4.5); put(s, 1, 9.0, 4.5)
	s._curse(s.players[0], 0, -1)
	var x := s.players[0].x
	run(s, 10, [Vector3i(-100, 0, 0), Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO])
	ok("проклятие разворачивает ход", s.players[0].x > x)
	run(s, 70, [Vector3i(-100, 0, 0), Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO])
	ok("проклятие передаётся касанием", s.players[1].curse == 0 and s.players[0].curse == -1, [s.players[0].curse, s.players[1].curse])

	s = clear()
	put(s, 0, 7.5, 4.5); put(s, 1, 9.8, 5.6); put(s, 2, 13, 8)
	s.items.append({"kind": Weight.SKULL, "x": 95000, "y": 45000, "t": 30})
	shot(s, 0, 7.9, 4.5, 1300, 0, 800)
	ev = run(s, 12)
	ok("ядро разбивает череп: облако проклинает того, кто рядом", has(ev, "burst") == 1 and s.players[1].curse >= 0 and s.players[0].curse < 0 and s.players[2].curse < 0, [has(ev, "burst"), s.players[1].curse, s.players[0].curse])

	# карта: зеркальная, поровну начинки, из угла есть куда идти
	var even := true
	var full := 0
	for n in 60:
		var z := Weight.new({"seed": n})
		for i in z.cells.size():
			var v := Vector2i(i % 15, i / 15)
			for q: Vector2i in Weight.mirrors(v):
				if z.cells[q.y * 15 + q.x] != z.cells[i] or z.loot.get(q.y * 15 + q.x, -1) != z.loot.get(i, -1): even = false
			if z.cells[i] == Weight.CRATE: full += 1
		for p in z.players: if z._blocked(p.x, p.y): even = false
	ok("карта одинакова для всех углов", even)
	ok("ящиков на поле не меньше 70", full / 60 >= 70, full / 60)

	# пределы, борта, повторяемость
	var peak := [0, 0, 0]
	var marks := []
	var wrong := {"ядро в колонне": 0, "боец в ящике": 0, "за бортом": 0, "нечётный подвоз": 0}
	for turn_ in 2:
		var z := Weight.new({"seed": 5})
		var bots := []
		for i in 4: bots.append(WeightBot.new(i, 77 + i, 0.6))
		var sum := 0
		var in_box := [0, 0, 0, 0]
		while not z.over:
			z.step(bots.map(func(v): return v.think(z)))
			for k in z.cores:
				sum = hash([sum, k.x, k.y, k.heat, k.state])
				if k.state == Weight.FLY and z.at(k.x / 10000, k.y / 10000) == Weight.PILLAR: wrong["ядро в колонне"] += 1
				if k.x < z.x0 or k.x > z.x1 or k.y < z.y0 or k.y > z.y1: wrong["за бортом"] += 1
			for p in z.players:
				for u in 3: peak[u] = maxi(peak[u], p.up[u])
				in_box[p.id] = in_box[p.id] + 1 if p.alive and z._blocked(p.x, p.y) else 0
				if in_box[p.id] > 40: wrong["боец в ящике"] += 1
		marks.append([sum, z.tick, z.winner])
	ok("усиления не выше трёх уровней", peak.max() <= 3, peak)
	ok("матч повторяется до последнего числа", marks[0] == marks[1], marks)
	ok("никто не застревает и не вылетает", wrong.values().max() == 0, wrong)
	s = clear({"press": [4, 6, 8, 10]})
	run(s, 11 * 60)
	ok("борта сходятся до 7 на 5", s.x0 == 40000 and s.y0 == 20000 and s.final())
	ok("бойцы остаются внутри", s.players.all(func(p): return p.x > s.x0 and p.x < s.x1 and p.y > s.y0 and p.y < s.y1))
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit(mini(bad, 1))
