extends SceneTree
## Большой бой на восьмерых: карты, честность, камера, горящая кнопка. godot --headless -s tests/large_rules.gd
var bad := 0
func ok(what: String, yes: bool, info = "") -> void:
	if not yes: bad += 1
	print(("  да  " if yes else "НЕТ  ") + what + ("" if yes else "  <- %s" % [info]))

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	# карты
	var even := true
	var open := true
	var starts := true
	for m in 60:
		var s := Weight.new({"big": 1, "arena": m % 5, "map": m / 5 % 3, "seed": m})
		for i in s.cells.size():
			for q: Vector2i in s.mirrors(Vector2i(i % s.W, i / s.W)):
				var j := q.y * s.W + q.x
				if s.cells[j] != s.cells[i] or s.loot.get(j, -1) != s.loot.get(i, -1) or s.grates.get(j, -1) != s.grates.get(i, -1) or s.ice.has(i) != s.ice.has(j): even = false
		var seen := {s.HUB: true}
		var line := [s.HUB]
		while not line.is_empty():
			var i: int = line.pop_back()
			for d in Weight.DIRS:
				var v := Vector2i(i % s.W, i / s.W) + d
				if v.x < 0 or v.y < 0 or v.x >= s.W or v.y >= s.H or seen.has(v.y * s.W + v.x) or s.cells[v.y * s.W + v.x] in [Weight.PILLAR, Weight.POST, Weight.BOILER]: continue
				seen[v.y * s.W + v.x] = true
				line.append(v.y * s.W + v.x)
		for i in s.cells.size():
			if not s.cells[i] in [Weight.PILLAR, Weight.POST, Weight.BOILER] and not seen.has(i): open = false
		for p in s.players:
			var free := 0
			for d in Weight.DIRS: free += int(s.empty(p.x / Weight.U + d.x, p.y / Weight.U + d.y))
			if s._blocked(p.x, p.y) or free < 2 or s.grates.has(s.cell(p.x, p.y)): starts = false
	ok("десять карт: четыре четверти одинаковы, добыча тоже", even)
	ok("из середины можно дойти до любой клетки", open)
	ok("каждый из восьми стоит свободно, выходов не меньше двух", starts)
	_huge()
	var z := Weight.new({"big": 1, "seed": 1, "arena": 0})
	var apart := []
	for p in z.players:
		var d := []
		for q in z.players: if q.id != p.id: d.append(roundi(Vector2(q.x - p.x, q.y - p.y).length() / Weight.U * 10))
		apart.append(d.min())
	ok("ближайший сосед у всех на одном расстоянии", apart.max() == apart.min() and apart.min() > 60, apart)
	# очередь хода: каждый из каждой пары первый в половине тиков
	var first := {}
	for t in 80:
		var row := range(8).map(func(n: int) -> int: return z.nth_at(t, n))
		var once := row.duplicate()
		once.sort()
		if once != range(8): ok("в каждом тике ходит каждый по разу", false, row)
		for i in 8:
			for j in range(i + 1, 8): first[[i, j]] = first.get([i, j], 0) + int(row.find(i) < row.find(j))
	ok("в любой паре первым ходят поровну", first.values().min() == 40 and first.values().max() == 40, [first.values().min(), first.values().max()])
	# бой: одинаков при повторе, не бесконечен, места раздаются все
	var ends := []
	for n in 2:
		var s := Weight.new({"big": 1, "seed": 11, "arena": 2})
		var bots := range(8).map(func(i: int) -> WeightBot: return WeightBot.new(i, 50 + i, 0.6))
		var h := 0
		while not s.over:
			s.step(bots.map(func(b: WeightBot) -> Array: return b.think(s)))
			h = hash([h, s.events])
		ends.append(h)
		var places := s.players.map(func(p: Weight.Player) -> int: return p.place)
		places.sort()
		if n == 0: ok("места с первого по восьмое", places == [1, 2, 3, 4, 5, 6, 7, 8] or s.tick >= int(s.rules.limit) * 60, places)
	ok("бой повторяется по seed до последнего события", ends[0] == ends[1])
	# обвал и сундук
	var c := Weight.new({"big": 1, "seed": 3, "arena": 0, "duel": false, "chest": 120})
	for p in c.players: p.safe = 99999
	while c.tick < 121: c.step(range(8).map(func(_i: int) -> Array: return Weight.NONE))
	ok("сундук падает в середину большого поля", c.cells[6 * 21 + 10] == Weight.CHEST)
	while c.phase < c.PRESS.size() - 1: c.step(range(8).map(func(_i: int) -> Array: return Weight.NONE))
	ok("в конце остаётся островок 7 на 5 вокруг середины", (c.x1 - c.x0) / Weight.U == 7 and (c.y1 - c.y0) / Weight.U == 5 and c.x0 + c.x1 == 21 * Weight.U and c.y0 + c.y1 == 13 * Weight.U, [c.x0, c.x1, c.y0, c.y1])
	# какая кнопка горит
	for q: Array in [[1, 0, 1, "слабое ядро: горит бросок"], [3, 0, 2, "сильное: горит рывок"], [3, 100, 0, "сильное, а рывок остывает: не горит ничего"], [0, 0, 0, "ничего не летит: темно"]]:
		var s := Weight.new({"big": 1, "seed": 1, "blocks": false})
		s.players[0].x = 60000; s.players[0].y = 65000; s.players[0].dash_cd = q[1]
		s.cores[0].x = 60000; s.cores[0].y = 65000
		if q[0] > 0:
			var k := s.cores[1]
			k.state = Weight.FLY; k.by = 1; k.power = q[0]; k.x = 100000; k.y = 65000; k.ang = Weight.N / 2; k.left = 60000
			s._speed(k, 380)
		ok(q[3], s.urge(s.players[0]) == q[2], s.urge(s.players[0]))
	# камера: свой боец всегда в кадре и не под пальцами, опасное ядро видно
	var game: Node = load("res://weight/main.tscn").instantiate()
	root.add_child(game)
	game.ladder.keep=false
	game.hud.menu.sfx_on=false;game.hud.menu.music_on=false
	# This legacy camera regression specifically tests touch controls, not PC tactical camera.
	game.hud.desk = false
	game.opt["classic"] = "1"
	for size: Vector2 in [Vector2(1560, 720), Vector2(1280, 720), Vector2(1280, 960)]:
		game.view.box = Rect2(0, 0 if size.x > 1500 else 56, size.x, size.y - (0 if size.x > 1500 else 56))
		var hidden := 0
		var under := []
		game.start(2)
		var s: Weight = game.sim
		for i in s.cells.size():
			var m := s.mid(i)
			s.players[0].x = m.x
			s.players[0].y = m.y
			game.view.cur = game.view._where()
			game.view.prev = game.view.cur
			for n in 60: game.view._process(0.1)
			var at: Vector2 = game.view.on_screen(Vector2(m) / Weight.U)
			if not Rect2(Vector2.ZERO, size).grow(-40).has_point(at): hidden += 1
			var fire := Vector2(size.x - 118, size.y - 150)
			if at.distance_to(fire) < 95 or at.distance_to(Vector2(124, size.y - 150)) < 95: under.append([i % s.W, i / s.W, Vector2i(at)])
		ok("экран %d на %d: боец всегда виден" % [size.x, size.y], hidden == 0, hidden)
		ok("экран %d на %d: боец не прячется под кнопкой броска и стиком" % [size.x, size.y], under.is_empty(), under)
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit(mini(bad, 1))

## Поле компьютера, 31 на 19: пять арен по три расстановки из weight/fields.gd.
func _huge() -> void:
	var bad_ := {"симметрия": [], "карманы": [], "места": [], "середина": [], "плиты": [], "тупики": [], "теснота": []}
	for a in 5:
		for m in 3:
			var name_ := "%d/%d" % [a, m]
			var s := Weight.new({"desktop": true, "big": 2, "arena": a, "map": m, "seed": a * 3 + m})
			if s.W != 31 or s.H != 19 or s.PLAYERS != 8: bad_["середина"].append(name_ + " размер")
			var stone := [Weight.PILLAR, Weight.POST, Weight.BOILER]
			var full := 0
			for i in s.cells.size():
				full += int(s.cells[i] != Weight.FREE)
				for q: Vector2i in s.mirrors(Vector2i(i % s.W, i / s.W)):
					var j := q.y * s.W + q.x
					if s.cells[j] != s.cells[i] or s.grates.has(i) != s.grates.has(j) or s.forges.has(i) != s.forges.has(j) or s.ice.has(i) != s.ice.has(j):
						if not name_ in bad_["симметрия"]: bad_["симметрия"].append(name_)
			if full < 40 or full > 120: bad_["теснота"].append([name_, full])
			var seen := {s.HUB: true}
			var line := [s.HUB]
			while not line.is_empty():
				var i: int = line.pop_back()
				for d in Weight.DIRS:
					var v := Vector2i(i % s.W, i / s.W) + d
					var j := v.y * s.W + v.x
					if v.x < 0 or v.y < 0 or v.x >= s.W or v.y >= s.H or seen.has(j) or s.cells[j] in stone: continue
					seen[j] = true
					line.append(j)
			for i in s.cells.size():
				if s.cells[i] in stone: continue
				if not seen.has(i): bad_["карманы"].append([name_, i % s.W, i / s.W])
				var ways := 0
				for d in Weight.DIRS:
					var v := Vector2i(i % s.W, i / s.W) + d
					if v.x >= 0 and v.y >= 0 and v.x < s.W and v.y < s.H and not s.cells[v.y * s.W + v.x] in stone: ways += 1
				if ways < 2: bad_["тупики"].append([name_, i % s.W, i / s.W])
			for y in range(7, 12):
				for x in range(11, 20):
					if s.cells[y * s.W + x] != Weight.FREE: bad_["середина"].append([name_, x, y])
			for p in s.players:
				var free := 0
				for d in Weight.DIRS: free += int(s.empty(p.x / Weight.U + d.x, p.y / Weight.U + d.y))
				if s._blocked(p.x, p.y) or free < 3 or s.grates.has(s.cell(p.x, p.y)): bad_["места"].append([name_, p.id])
			if s.forges.size() != 4 or s.forges.keys().any(func(i: int) -> bool: return s.cells[i] != Weight.FREE or s.grates.has(i)): bad_["плиты"].append([name_, s.forges])
	for what: String in bad_: ok("большое поле компьютера: %s в порядке" % what, bad_[what].is_empty(), bad_[what])
