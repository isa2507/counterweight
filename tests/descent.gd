extends SceneTree
## Кампания: броня Литейщика, сбитый замах, свои своих не бьют, фазы, конец, награда, весь путь от меню до итога.
## Без чисел - правила и путь, с числами «от до» - спуски ботом: ничего не зависает, одинаковое начало даёт одинаковый бой.
var bad := 0
func ok(yes: bool, what: String) -> void:
	print("да  " if yes else "НЕТ ", what)
	if not yes: bad += 1

func room(n: int, more := {}) -> Weight: return Weight.new(Descent.rules(n, 7).merged(more))
func idle(s: Weight, n: int) -> Array:
	var seen := []
	for k in n:
		s.step(range(8).map(func(_i: int) -> Array: return Weight.NONE))
		for e: Dictionary in s.events: seen.append(e.e)
	return seen
func strike(s: Weight, i: int, by: int, power: int) -> Array:
	s.events.clear()
	s._hit(s.players[i], by, s.bite(power, s.exposed(s.players[i])), "fly", 0, 0, s.players[i].x, s.players[i].y)
	return s.events.map(func(e: Dictionary) -> String: return e.e)

func rules_() -> void:
	for n in Descent.ROOMS.size():
		var r := room(n)
		ok(r.descent.alive(r) == Descent.ROOMS[n].foes.size() and r.players[0].alive, "зал %d: на месте ты и %d врагов" % [n + 1, r.descent.alive(r)])
	var s := room(3)
	idle(s, 30)
	var b := s.players[1]
	var full := b.hp
	ok(b.armor and b.full == full and full >= 10, "у Литейщика броня и %d делений" % full)
	var got := strike(s, 1, 0, 3)
	ok(b.hp == full and "clank" in got, "закрытого не берёт и смертельный")
	idle(s, 30)
	b.gap = 60
	strike(s, 1, 0, 3)
	ok(b.hp == full - 4, "открытому смертельный снимает четыре")
	s = room(3)
	idle(s, 30)
	b = s.players[1]
	b.core = 1
	s.cores[1].state = Weight.HOLD
	s.cores[1].wound = 20
	got = strike(s, 1, 0, 1)
	ok("broke" in got and b.gap > 0 and b.hp == full and s.cores[1].state == Weight.HOME, "сбитый в замахе открывается, здоровье цело")
	s = room(0)
	idle(s, 30)
	strike(s, 2, 1, 3)
	ok(s.players[2].hp == 1 and s.players[2].alive, "свои своих не бьют")
	strike(s, 2, 0, 1)
	ok(not s.players[2].alive, "Кочегара берёт лёгкий")
	ok("rise" in idle(s, 400), "на смену выходит следующий")
	s = room(3)
	idle(s, 10)
	s.players[1].hp = 6
	s.players[0].hp = 5
	got = idle(s, 660)
	var hot := Weight.new(Descent.rules(3, 5))
	hot.players[1].safe = 0
	var rings := 0
	for n in 60:
		hot.tick += 1
		hot.events.clear()
		hot._hit(hot.players[1], 0, 1, "steam", 0, 0, 0, 0)
		rings += hot.events.size()
	ok(rings == 1 and hot.players[1].safe == 0, "броня в пару звякает один раз и не делает хозяина неуязвимым")
	ok("boss_phase" in got and "poured" in got and s.descent.phase == 2, "на двух третях здоровья льётся расплав")
	s.players[1].hp = 3
	s.players[1].alive = true
	s.players[0].safe = 9999
	got = idle(s, 1000)
	ok(s.descent.phase == 3 and "rise" in got and "warn" in got and "ruin" in got, "на последней трети выходят кочегары и рушится край")
	s.players[1].hp = 1
	s.players[1].gap = 60
	s.players[1].safe = 0
	s.descent.calm = 0
	strike(s, 1, 0, 2)
	idle(s, 200)
	ok(s.over and s.winner == 0 and s.descent.alive(s) == 0, "с Литейщиком гаснут подручные, победа")
	s = room(1, {"carry": 2})
	ok(s.players[0].hp == 2, "здоровье приходит из прошлого зала")
	strike(s, 0, 1, 3)
	idle(s, 200)
	ok(s.over and s.winner == -1, "погиб - спуск окончен")

func way() -> void:
	var l := WeightLadder.new()
	l.keep = false
	ok(not l.has_ball(Heroes.LADLE) and not range(Heroes.SOLD, Heroes.WHO.size()).any(func(i: int) -> bool: return l.buy(i)), "ядро босса не дано сразу и врагов не купить")
	var g: Node = load("res://weight/main.tscn").instantiate()
	g.opt = {"room": "4"}
	root.add_child(g)
	for i in 3: await process_frame
	g.ladder = l
	l.drill = true
	g.hud.menu.ladder = l
	g.hud.menu.open("campaign")
	g.hud.menu._tap("descent")
	for i in 20: await physics_frame
	ok(g.mode == 5 and g.sim.descent != null and g.sim.descent.final_(), "из меню начинается спуск")
	ok(Descent.cast_(3).all(func(k: int) -> bool: return Heroes.sheets(Descent.KIND[k].look).all(func(f: String) -> bool: return WeightView.art.has(f))), "рисунки хозяина и кочегаров готовы до боя")
	g.sim.players[1].hp = 1
	g.sim.players[1].gap = 60
	g.sim._hit(g.sim.players[1], 0, 2, "fly", 0, 0, g.sim.players[1].x, g.sim.players[1].y)
	for i in 600:
		await physics_frame
		if g.hud.menu.screen == "result": break
	ok(g.hud.menu.screen == "result" and g.hud.menu.delve.get("first", false), "победа открывает итог")
	ok(l.coins == WeightLadder.SUNK_FIRST and l.has_ball(Heroes.LADLE) and l.deep == 4, "за первую победу ядро и %d гирь" % l.coins)
	ok(l.delve(4).coins == WeightLadder.SUNK_NEXT, "за следующие %d" % WeightLadder.SUNK_NEXT)
	var book := l.pack()
	var l2 := WeightLadder.new()
	l2.keep = false
	l2.unpack(book)
	ok(l2.sunk == 2 and l2.deep == 4 and l2.has_ball(Heroes.LADLE), "запись это помнит")
	g.opt = {}
	g.hud.menu._tap("descent")
	for i in 20: await physics_frame
	ok(g.sim.descent.room == 0 and g.sim.players[0].hp == 5, "«Ещё раз» начинает с первого зала")
	g.sim._fell(g.sim.players[0], 1)
	for i in 600:
		await physics_frame
		if g.hud.menu.screen == "result": break
	ok(g.hud.menu.screen == "result" and not g.hud.menu.delve.won, "гибель открывает итог")
	ok(WeightView.TEAM[1] == WeightView.FOE, "враги одного цвета")
	g.start(2, false)
	ok(WeightView.TEAM == WeightView.CREW, "в обычном бою цвета прежние")
	g.queue_free()

func play(m: int, n: int) -> Array:
	var s := Weight.new(Descent.rules(n, 100 * m + n).merged({"tricks": [m % 22]}))
	seed(m * 10 + n)
	var b := WeightBot.new(0, m, 0.9)
	while not s.over and s.tick < 18000:
		var inp := [b.think(s)]
		for i in range(1, 8): inp.append(s.descent.foe(s, i))
		s.step(inp)
	return [s.over, s.winner, s.tick, s.players[0].hp, s.players[0].x]

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() < 2 or not a[0].is_valid_int():
		rules_()
		await way()
	else:
		var won := 0
		for m in range(int(a[0]), int(a[1])):
			for n in Descent.ROOMS.size():
				var r := play(m, n)
				won += int(r[1] == 0)
				ok(r[0], "спуск %d, зал %d: %s, %d с, здоровье %d" % [m, n + 1, "пройден" if r[1] == 0 else "проигран", r[2] / 60, r[3]])
		ok(play(int(a[0]), 0) == play(int(a[0]), 0), "одинаковое начало - одинаковый бой")
		ok(won > 0, "залы проходимы: %d" % won)
	print("ИТОГ: ", "всё" if bad == 0 else "ошибок %d" % bad)
	quit(mini(bad, 1))
