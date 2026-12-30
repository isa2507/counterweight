extends SceneTree
## Проверка правил «Выбей с арены»: godot --headless -s tests/ring_rules.gd
var bad := 0
const STAY := [0, 0, 0, -1, 0, 0, 0]
const U := Weight.U

func ok(name: String, yes: bool, info = "") -> void:
	if not yes: bad += 1
	print("  да " if yes else "НЕТ  ", name, "" if yes else "  <- %s" % [info])

func bare(change := {}) -> Ring:                # ровная плита без ящиков, обвала и подвоза
	return Ring.new(change.merged({"seed": 3, "items": false, "blocks": false, "chest": 0, "duel": false, "supply": [999999, 999999], "crumble": [9000, 9001], "end": [9002, 9003], "melt": [9000, 10]}))

func put(s: Ring, i: int, x: float, y: float) -> void:
	s._stand(i, int(x * U), int(y * U))
	s.players[i].safe = 0

func away(s: Ring, keep: Array) -> void:        # лишних по дальним углам
	for i in 4:
		if not keep.has(i): put(s, i, 13.5, 1.5 if i % 2 else 7.5)

func inp(own := STAY) -> Array: return [own, STAY, STAY, STAY]

func shot(s: Ring, i: int, x: float, y: float, power: int, a := 2048) -> Weight.Core:   # чужое ядро уже летит с разгоном
	var c := s.cores[i]
	c.x = int(x * U); c.y = int(y * U)
	c.state = Weight.FLY
	c.by = i
	c.power = power
	c.ang = a
	c.heat = s.rules.steps[power - 1]
	c.bounces = 0
	c.left = 90000
	c.born = s.tick - 60
	s._speed(c, s.rules.fly[power - 1])
	return c

func hit_fly(crack: int, power: int) -> Dictionary:
	var s := bare()
	away(s, [0, 1])
	put(s, 0, 9.5, 4.5); put(s, 1, 13.0, 4.5)
	s.players[0].crack = crack
	shot(s, 1, 10.6, 4.5, power)
	var x := s.players[0].x
	var got := {"hit": false, "fell": false, "soft": false}
	for t in 60:
		s.step(inp())
		for e in s.events:
			if e.e == "hit" and e.p == 0: got.hit = true; got.soft = e.soft
			if e.e == "edge" and e.p == 0: got.fell = true
	got.far = (x - s.players[0].x) / float(U)
	got.crack = s.players[0].crack
	return got

func _init() -> void:
	# старт
	var s := Ring.new({"seed": 5})
	ok("старт: у всех три жизни, целая броня, ни усилений, ни оружия", s.players.all(func(p): return p.hp == 3 and p.crack == 0 and p.up == [0, 0, 0] and p.forge < 0))
	var near := 99.0
	for a in 4:
		for b in a: near = minf(near, Vector2(s.players[a].x - s.players[b].x, s.players[a].y - s.players[b].y).length() / U)
	ok("старт: до ближайшего соперника не меньше пяти клеток", near >= 5.0, near)
	for a in 5:
		for m in 2:
			var z := Ring.new({"seed": 1, "arena": a, "map": m})
			var even := true
			for y in range(1, 8):
				for x in range(1, 14):
					var i := y * 15 + x
					for j: int in [y * 15 + 14 - x, (8 - y) * 15 + x]: even = even and z.tiles[i] == z.tiles[j] and z.cells[i] == z.cells[j] and z.loot.get(i, -1) == z.loot.get(j, -1)
			ok("арена %d, вариант %d: четыре четверти одинаковы, плита цельная" % [a, m], even and Ring._whole(z.tiles) and Ring.SPAWN.all(func(q): return z.empty(q.x, q.y)))

	# удар
	var a1 := hit_fly(0, 1); var a2 := hit_fly(0, 2); var b2 := hit_fly(90, 2)
	ok("удар бьёт и ломает броню", a1.hit and a1.crack > 0 and a2.crack > a1.crack, [a1, a2])
	ok("сильнее раскрутка - дальше летит", a2.far > a1.far, [a1.far, a2.far])
	ok("разбитая броня - летит ещё дальше", b2.far > a2.far or b2.fell, [a2.far, b2.far])
	s = bare(); away(s, [0, 1]); put(s, 0, 9.5, 4.5); put(s, 1, 10.7, 4.5)
	var c := shot(s, 1, 10.5, 4.5, 2); c.born = s.tick
	var soft := false
	for t in 10:
		s.step(inp())
		for e in s.events: if e.e == "hit" and e.p == 0: soft = e.soft
	ok("вплотную, без разгона, удар слабый", soft)

	# рывок
	s = bare(); away(s, [0, 1]); put(s, 0, 9.5, 4.5); put(s, 1, 13.0, 4.5)
	shot(s, 1, 10.7, 4.5, 2)
	var hurt := false; var dodge := false
	for t in 40:
		s.step(inp([100 if t < 12 else 0, 0, 0, -1, 0, 0, 1 if t == 0 else 0]))      # прямо навстречу ядру
		for e in s.events:
			if e.e == "hit" and e.p == 0: hurt = true
			if e.e == "dodge" and e.p == 0: dodge = true
	ok("рывок проходит сквозь летящее ядро", not hurt and dodge, [hurt, dodge])
	ok("рывок остывает: сразу второй нельзя", not s.can_dash(s.players[0]))
	for t in 130: s.step(inp())
	ok("через две секунды рывок готов", s.can_dash(s.players[0]), s.players[0].dash_cd)

	# край
	s = bare(); away(s, [0]); put(s, 0, 1.6, 4.5)
	for t in 120: s.step(inp([-100, 0, 0, -1, 0, 0, 0]))
	ok("пешком за край не выйти", s.players[0].alive and s.players[0].fall == 0 and s.players[0].x >= U, s.players[0].x)
	s = bare(); away(s, [0]); put(s, 0, 1.4, 4.5)
	var left := -1; var rose := -1
	for t in 300:
		s.step(inp([-100, 0, 0, -1, 0, 0, 1 if t == 0 else 0]))
		for e in s.events:
			if e.e == "sunk" and e.p == 0: left = e.left; rose = s.tick
			if e.e == "rise" and e.p == 0: rose = s.tick - rose
	ok("вылетел и не спасся: минус жизнь", left == 2, left)
	ok("возвращается через %.1f с с целой бронёй и ненадолго неуязвим" % (rose / 60.0), rose > 60 and rose < 150 and s.players[0].alive and s.players[0].crack == 0, rose)

	# спасение цепью
	for rescue in 2:
		s = bare(); away(s, [0]); put(s, 0, 1.4, 4.5)
		c = s.cores[0]; c.state = Weight.LIE; c.by = 0; c.x = 4 * U; c.y = 45000
		s.players[0].core = -1
		var saved := false
		for t in 90:
			var press: int = rescue if s.players[0].fall > 0 else 0
			s.step(inp([-100 if t < 2 else 0, 0, 0, -1, 0, press, 1 if t == 0 else 0]))
			for e in s.events: if e.e == "save" and e.how == "chain": saved = true
		ok("ядро на арене и нажал «К ядру»: цепь вытащила" if rescue else "не нажал: упал", saved == (rescue == 1) and s.players[0].hp == (3 if rescue else 2), [saved, s.players[0].hp])

	# отбив
	s = bare(); away(s, [0, 1]); put(s, 0, 6.5, 4.5); put(s, 1, 10.5, 4.5)
	shot(s, 0, 7.6, 4.5, 1, 0); shot(s, 1, 9.4, 4.5, 1, 2048)
	var clash := false; hurt = false
	for t in 60:
		s.step(inp())
		for e in s.events:
			if e.e == "clash": clash = true
			if e.e == "hit": hurt = true
	ok("ядро в ядро: оба отлетели, никто не ранен", clash and not hurt, [clash, hurt])
	ok("отбивший не получает ни усиления, ни горячего ядра", s.cores.all(func(q): return q.warm == 0) and s.players[0].forge < 0)

	# усиления слабые, оружие кончается
	ok("усиления вместе дают не больше 40% к силе и 12% к ходу", s.rules.heat_up[3] <= 140 and s.rules.run_up[3] <= 112, [s.rules.heat_up, s.rules.run_up])
	s = bare(); away(s, [0]); put(s, 0, 4.5, 4.5)
	s.players[0].forge = Weight.HEAT; s.players[0].charge = 3
	var burst := 0
	for t in 60 * 14:
		var hold := int(t % 160 < 50)
		s.step(inp([0, 0, hold, 0, 0, 0, 0]))
		for e in s.events: if e.e == "burst": burst += 1
	ok("«Взрыв» срабатывает ровно три раза и кончается", burst == 3 and s.players[0].forge < 0, [burst, s.players[0].forge, s.players[0].charge])

	# обвал
	s = Ring.new({"seed": 9, "arena": 0, "map": 0, "supply": [999999, 999999], "chest": 0, "melt": [9000, 10]})
	var warn := true; var whole := true; var red := {}
	while s.tick < 150 * 60:
		for p in s.players: p.safe = 9; p.hp = 3
		s.step([STAY, STAY, STAY, STAY])
		for e in s.events:
			if e.e == "doom": for i in e.cells: red[i] = s.tick
			if e.e == "sink":
				warn = warn and red.has(e.c) and s.tick - red[e.c] >= 149
		if s.tick % 60 == 0 and s.doom.is_empty(): whole = whole and Ring._whole(s.tiles)
		if s.over: break
	ok("каждая плита перед падением краснеет 2,5 секунды", warn)
	ok("оставшийся кусок всегда цельный", whole)
	ok("к концу остаётся одна плита", s.tiles.count(1) <= 1 or s.over, s.tiles.count(1))

	# исход и повторяемость
	for sd in 3:
		var res := []
		for again in 2:
			var z := Ring.new({"seed": sd, "arena": sd})
			var bots := range(4).map(func(i): return RingBot.new(i, sd * 7 + i, 0.6))
			while not z.over and z.tick < 200 * 60: z.step(bots.map(func(b): return b.think(z)))
			var first := z.players.filter(func(p): return p.place == 1)
			res.append([z.tick, first.map(func(p): return p.id), z.players.map(func(p): return [p.kills, p.throws, p.x])])
			if again == 0: ok("бой %d кончился сам за %d с, победитель один" % [sd, z.tick / 60], z.over and first.size() == 1 and z.tick < 160 * 60, res)
		ok("бой %d повторяется шаг в шаг" % sd, res[0] == res[1])
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit(int(bad > 0))
