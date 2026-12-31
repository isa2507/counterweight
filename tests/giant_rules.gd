extends SceneTree
## Железный великан: приход, три удара, топка на спине, чьё ядро. godot --headless -s tests/giant_rules.gd
const U := Weight.U
var bad := 0
func ok(what: String, yes: bool, info = "") -> void:
	if not yes: bad += 1
	print(("  да  " if yes else "НЕТ  ") + what + ("" if yes else "  <- %s" % [info]))

func _init() -> void:
	_run.call_deferred()

func idle(n := 8) -> Array: return range(n).map(func(_i): return Weight.NONE)

## Бой, где великан вот-вот встанет: все стоят по углам и не мешают.
func field(seed_ := 5, extra := {}) -> Weight:
	var s := Weight.new({"desktop": true, "big": 2, "arena": 1, "map": 0, "seed": seed_}.merged(extra))
	s.tick = int(s.rules.giant[0]) - Weight.COMING - 1
	s.rules.supply = [999999, 999999]
	for i in s.cells.size(): s.cells[i] = Weight.FREE
	s.grates.clear()
	for p in s.players: p.safe = 0
	return s

func run(s: Weight, n: int, inp = null) -> Array:
	var out := []
	for i in n:
		s.step(idle() if inp == null else inp.call(s))
		for e: Dictionary in s.events: out.append(e.merged({"at": s.tick}))
	return out

func has(ev: Array, name_: String) -> int: return ev.filter(func(e): return e.e == name_).size()

func put(s: Weight, i: int, dx: float, dy: float) -> void:
	var m := s.mid(s.HUB)
	s.players[i].x = m.x + int(dx * U)
	s.players[i].y = m.y + int(dy * U)
	s.cores[i].x = s.players[i].x
	s.cores[i].y = s.players[i].y
	s.cores[i].state = Weight.HOME

func _run() -> void:
	var s := field()
	var ev := run(s, 1)
	ok("место видно за пять секунд", has(ev, "giant_soon") == 1 and s.coming() == Weight.COMING and s.giant == null, s.coming())
	s.cells[s.HUB + 1] = Weight.PILLAR
	s.cells[s.HUB - s.W] = Weight.CRATE
	put(s, 0, 1.6, 0)
	var hp := s.players[0].hp
	ev = run(s, Weight.COMING)
	ok("встал в центре, под ним всё в щепки", s.giant != null and s.cells[s.HUB + 1] == Weight.FREE and s.cells[s.HUB - s.W] == Weight.FREE)
	ok("стоявшего рядом отбросил, но не ранил", s.players[0].hp == hp and s.players[0].kx > 0, [s.players[0].hp, s.players[0].kx])
	ok("здоровье по числу живых", s.giant.most == int(s.rules.giant[1]) + 8 * int(s.rules.giant[2]), s.giant.most)
	run(s, 60)
	var g := s.giant
	ok("сквозь великана не пройти", Vector2(s.players[0].x - g.x, s.players[0].y - g.y).length() >= Giant.BODY + Weight.PR - 500)

	# кулак: круг виден заранее, вышедшего не задевает
	for stay in [true, false]:
		s = field()
		run(s, Weight.COMING + 72)
		g = s.giant
		put(s, 0, 2.6, 0)
		g.face = 0
		ev = []
		var before := s.players[0].hp
		var shown := 0
		for i in 400:
			var out: Array = run(s, 1, func(q): return [Weight.NONE if stay or g.state != Giant.FIST else [100, 0, 0, -1, 0, 0, 0]] + idle(7))
			ev += out
			if g.state == Giant.FIST: shown += 1
			if has(ev, "giant_slam") > 0: break
		ok("замах кулака виден больше секунды", shown >= 60, shown)
		if stay: ok("кто остался в круге, теряет 2", before - s.players[0].hp == 2, s.players[0].hp)
		else: ok("кто вышел, цел", before == s.players[0].hp, s.players[0].hp)

	# бегущему бьёт наперерез, в ярости бьёт дважды подряд
	s = field()
	run(s, Weight.COMING + 72)
	g = s.giant
	put(s, 0, -1.5, 3.0)
	g.face = Weight.N / 4
	g.rage = true
	var aims := []
	ev = []
	for i in 300:
		var out: Array = run(s, 1, func(_q): return [[60, 0, 0, 0, 0, 0, 0]] + idle(7))
		ev += out
		for e: Dictionary in out: if e.e == "giant_wind" and e.what == Giant.FIST: aims.append(g.tx - s.players[0].x)
		if has(ev, "giant_slam") >= 2: break
	ok("бьёт туда, куда бегут", aims.size() > 0 and aims[0] > 5000, aims)
	var hits: Array = ev.filter(func(e): return e.e == "giant_slam").map(func(e): return e.at)
	ok("в ярости второй кулак сразу за первым", hits.size() == 2 and hits[1] - hits[0] == Giant.SECOND, hits)

	# ядро по полосе: колонна останавливает, шаг вбок спасает
	s = field()
	run(s, Weight.COMING + 72)
	g = s.giant
	for i in range(1, 8): s.players[i].alive = i < 3
	put(s, 0, 7, 0)
	put(s, 1, -18, 9)
	put(s, 2, -18, -9)
	g.face = 0
	var hurt := s.players[0].hp
	ev = run(s, 260)
	ok("вдаль бросает ядро, стоящий в полосе теряет 2", has(ev, "giant_throw") >= 1 and hurt - s.players[0].hp == 2, [has(ev, "giant_throw"), s.players[0].hp])
	s = field()
	run(s, Weight.COMING + 72)
	g = s.giant
	put(s, 0, 7, 0)
	g.ang = 0
	s.cells[s.HUB + 4] = Weight.PILLAR
	ok("за колонной ядро не достанет", g._lane(s) < 45000, g._lane(s))

	# топот: одно деление, рывок и блок спасают
	for how in ["стоит", "блок", "рывок"]:
		s = field()
		run(s, Weight.COMING + 72)
		g = s.giant
		put(s, 0, 3.4, 0)
		put(s, 1, -3.4, 0)
		s.players[0].face = Weight.N / 2
		g._go(Giant.STOMP, 2)
		var full := s.players[0].hp
		for i in 30:
			var gap := s.players[0].x - g.x - g.wave - Weight.PR
			var near_ := g.wave > 0 and gap > 0 and gap < 7000
			run(s, 1, func(_q): return [[100 if how == "рывок" else 0, 0, 0, Weight.N / 2, int(how == "блок"), 0, int(how == "рывок" and near_)]] + idle(7))
		ok("топот: %s - снял %d" % [how, full - s.players[0].hp], full - s.players[0].hp == (1 if how == "стоит" else 0), s.players[0].hp)

	# топка
	s = field()
	run(s, Weight.COMING + 72)
	g = s.giant
	g.face = 0
	var full := g.hp
	g.hurt(s, 0, 2, g.x + U, g.y)
	ok("в грудь - как обычно", full - g.hp == 2, full - g.hp)
	g.hurt(s, 0, 2, g.x - U, g.y)
	ok("в топку - вдвое", full - g.hp == 6, full - g.hp)
	# удар настоящим ядром: останавливается об него и засчитан один раз
	put(s, 0, -4, 0)
	g._go(Giant.REST, 500)
	full = g.hp
	ev = run(s, 60, func(q): return [[0, 0, int(q.tick % 1000 != 0 and s.players[0].throws == 0 and s.cores[0].heat < 300), 0, 0, 0, 0]] + idle(7))
	ok("лёгкий бросок в спину снял 2 и упал рядом", full - g.hp == 2 and s.cores[0].state != Weight.FLY and has(ev, "whiff") == 0, [full - g.hp, s.cores[0].state])

	# смерть: ядро тому, кто добил, на двадцать секунд
	g.hurt(s, 3, 99, g.x + U, g.y)
	ok("добил - ядро твоё", s.players[3].titan == int(s.rules.titan[0]) and g.hp == 0, s.players[3].titan)
	ok("из него сыплются три усиления", s.items.size() == 3, s.items.size())
	run(s, 101)
	ok("и поле снова свободно", s.giant == null)
	put(s, 3, 0, 0)
	put(s, 4, 0, 5)
	run(s, 1)
	ok("ядро стало большим", s.cores[3].big)
	var walk := s.players[3].x
	run(s, 60, func(_q): return idle(3) + [[100, 0, 0, 0, 0, 0, 0]] + idle(4))
	var slow := s.players[3].x - walk
	walk = s.players[4].x
	run(s, 60, func(_q): return idle(4) + [[100, 0, 0, 0, 0, 0, 0]] + idle(3))
	ok("хозяин идёт медленнее", slow * 100 / (s.players[4].x - walk) < 78, [slow, s.players[4].x - walk])
	put(s, 3, -4, 0)
	put(s, 0, -9, 8)
	put(s, 5, 0, 0)
	s.cells[s.HUB - 3] = Weight.CRATE
	s.cells[s.HUB - 2] = Weight.IRON
	full = s.players[5].hp
	var t0 := s.players[3].throws
	run(s, 160, func(_q): return idle(3) + [[0, 0, int(s.players[3].throws == t0 and s.cores[3].heat < 300), 0, 0, 0, 0]] + idle(4))
	ok("лёгкий удар им проламывает ящики и снимает 2", full - s.players[5].hp == 2 and s.cells[s.HUB - 2] == Weight.FREE, [full - s.players[5].hp, s.cells[s.HUB - 2]])
	run(s, int(s.rules.titan[0]))
	ok("через двадцать секунд снова обычное", s.players[3].titan == 0 and not s.cores[3].big)

	# не приходит к двоим и сам уходит
	s = field()
	for i in range(2, 8): s.players[i].alive = false
	run(s, Weight.COMING + 10)
	ok("когда остались двое, не приходит", s.giant == null and s.duel > 0)
	s = field(5, {"giant": [120 * 60, 16, 5, 200]})
	ev = run(s, Weight.COMING + 320)
	ok("не добили - остывает и уходит без награды", s.giant == null and has(ev, "giant_gone") == 1 and has(ev, "giant_down") == 0)

	# одинаковый ввод - одинаковый бой, и ничто не ломается с ботами
	var sums := []
	for k in 2:
		s = Weight.new({"desktop": true, "big": 2, "arena": 2, "seed": 11})
		s.tick = 118 * 60
		var bots := range(8).map(func(i): return WeightBot.new(i, 40 + i, 0.6))
		var n := 0
		while n < 2400 and not s.over:
			n += 1
			s.step(bots.map(func(b): return b.think(s)))
		var line := [s.tick, s.dice]
		for p in s.players: line.append_array([p.x, p.y, p.hp])
		sums.append(line)
	ok("бой с великаном повторяется в точности", sums[0] == sums[1], sums)
	print("ИТОГ: %s" % ("всё да" if bad == 0 else "%d НЕТ" % bad))
	quit(1 if bad else 0)
