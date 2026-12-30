extends SceneTree
## Касания: бросок с прицелом, стик и пауза при любых номерах пальцев. Телефон нумерует пальцы как хочет, бывают и отрицательные.
## godot --headless -s tests/weight_touch.gd
var bad := 0
var game: Node

func ok(what: String, yes: bool, info = "") -> void:
	print("  да " if yes else "  НЕТ ", what, "" if yes else " %s" % [info])
	if not yes: bad += 1

func touch(id: int, at: Vector2, on: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = id
	e.position = at
	e.pressed = on
	game.hud._input(e)

func drag(id: int, at: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = id
	e.position = at
	game.hud._input(e)

## Ядро бойца by вот-вот попадёт слабым ударом в другого (я и сосед).
func _initialize() -> void:
	game = load("res://weight/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ladder.keep = false
	game.set_physics_process(false)                    # тики считаем сами
	seed(4)                                            # одни и те же боты и арена: проверяем пальцы, а не удачу
	game.opt["arena"] = "0"
	game.opt["map"] = "0"
	game.opt["classic"] = "1"                          # правила телефона, даже если проверка идёт на компьютере
	game.hud.desk = false
	for id: int in [0, 7, -1, -2, -1550254330, 2147483647, -2147483648]:
		game.start(0)
		game.wait = 0
		var c: Vector2 = game.hud.fire_pos()
		var z: Weight = game.sim
		for n in 5: game._physics_process(0.016)
		touch(id, c, true)
		for n in 4:
			drag(id, c + Vector2(0, 20 * (n + 1)))
			game._physics_process(0.016)
		for n in 70: game._physics_process(0.016)
		var held: bool = z.players[0].core == 0 and z.players[0].aim == Weight.Q
		touch(id + 1 if id < 2147483647 else 5, game.hud.home(), true)
		drag(id + 1 if id < 2147483647 else 5, game.hud.home() + Vector2(76, 0))
		game._physics_process(0.016)
		var led: bool = game.hud.stick.x > 0.9
		touch(id, c + Vector2(0, 80), false)
		game._physics_process(0.016)
		var t: Array = z.events.filter(func(e): return e.e == "throw" and e.p == 0)
		ok("палец №%d: прицел, сила 2, стик и бросок вниз" % id, held and led and t.size() == 1 and t[0].a == Weight.Q and t[0].power == 2, [held, led, t])
	game.start(0)
	game.wait = 0
	for n in 5: game._physics_process(0.016)
	var c: Vector2 = game.hud.fire_pos()
	touch(3, c, true)
	drag(3, c + Vector2(80, 0))
	for n in 20: game._physics_process(0.016)
	game._pause()
	touch(4, c, true)                                  # «Продолжить» на паузе не должно стать броском
	touch(4, c, false)
	game._resume()
	var flew := 0
	for n in 60:
		game._physics_process(0.016)
		flew += game.sim.events.filter(func(e): return e.e == "throw" and e.p == 0).size()
	ok("пауза гасит раскрутку, само ничего не бросается", flew == 0 and game.sim.players[0].core < 0, [flew, game.sim.players[0].core])
	# дрожь и срыв пальца не портят прицел, быстрый разворот слушается сразу
	var way := func(moves: Array, last: Vector2) -> int:
		game.start(0)
		game.wait = 0
		for i in range(1, 4): game.sim.players[i].safe = 9999      # чтобы прицел ни к кому не лип
		for n in 5: game._physics_process(0.016)
		touch(2, c, true)
		for v: Vector2 in moves:
			drag(2, c + v)
			game._physics_process(0.016)
		if last != Vector2.INF: drag(2, c + last)
		touch(2, c + (last if last != Vector2.INF else moves[-1]), false)
		for n in 20:
			game._physics_process(0.016)
			for e in game.sim.events: if e.e == "throw" and e.p == 0: return Weight.turn(e.a)
		return 9999
	var shake := []
	for n in 30: shake.append(Vector2(90, 4 if n % 2 else -4))
	var got: int = way.call(shake, Vector2(90, 9))
	ok("дрожащий палец и срыв при отрыве: прицел ровный", absi(got) * 360.0 / Weight.N < 2.0, got * 360.0 / Weight.N)
	var flip := []
	for n in 20: flip.append(Vector2(90, 0))
	for n in 2: flip.append(Vector2(0, 90))
	got = way.call(flip, Vector2.INF)
	ok("быстро развернул и отпустил: полетело туда, куда развернул", absi(got - Weight.Q) * 360.0 / Weight.N < 4.0, got * 360.0 / Weight.N)
	got = way.call([Vector2(0, -30), Vector2(0, -60), Vector2(0, -90)], Vector2.INF)
	ok("короткий рывок пальцем: туда, куда дёрнул", absi(got + Weight.Q) * 360.0 / Weight.N < 4.0, got * 360.0 / Weight.N)
	game.start(0)
	game.wait = 0
	var z2: Weight = game.sim
	z2.sweep()
	for i in 4:
		z2.players[i].x = [45000, 95000, 15000, 135000][i]
		z2.players[i].y = [45000, 45000, 85000, 85000][i]
	var pull := []
	z2.players[0].core = 0
	for deg in [0, 3, 5, 9, 20]: pull.append(snappedf(Weight.turn(game._magnet(z2.players[0], deg * Weight.N / 360)) * 360.0 / Weight.N, 0.1))
	ok("прицел чуть липнет к врагу, издалека не мешает", absf(pull[0]) < 0.3 and pull[1] < 2.0 and pull[2] < 4.0 and pull[3] > 8.8 and pull[4] > 19.8, pull)
	# кнопки: рывок, отбор и спасение из провала
	for id: int in [0, -1550254330, 2147483647]:
		seed(4)
		game.start(2)
		game.wait = 0
		var u: Weight = game.sim
		for i in range(1, 4): game.bots[i].calm = true
		for n in 5: game._physics_process(0.016)
		touch(id, game.hud.dash_pos(), true)
		game._physics_process(0.016)
		var moved: bool = u.players[0].dash > 0
		touch(id, game.hud.dash_pos(), false)
		for n in 40: game._physics_process(0.016)
		touch(id, game.hud.grab_pos(), true)
		game._physics_process(0.016)
		var caught: bool = u.players[0].grab > 0
		touch(id, game.hud.grab_pos(), false)
		for n in 60: game._physics_process(0.016)
		u.cores[0].state = Weight.LIE
		u.cores[0].by = 0
		u.cores[0].t = 200
		u.cells.fill(Weight.FREE)
		u.cores[0].x = u.players[0].x + (40000 if u.players[0].x < 75000 else -40000)
		u.cores[0].y = u.players[0].y
		touch(id, game.hud.leap_pos(), true)
		game._physics_process(0.016)
		ok("палец №%d, главный бой: рывок, отбор, «К ядру»" % id, moved and caught and u.players[0].pull > 0, [moved, caught, u.players[0].pull])
		touch(id, game.hud.leap_pos(), false)
		game.start(2, true)
		game.wait = 0
		var r: Ring = game.sim
		for i in range(1, 4): game.bots[i].calm = true
		for n in 5: game._physics_process(0.016)
		var h: Node = game.hud
		var spread: float = [h.dash_pos().distance_to(h.fire_pos()), h.dash_pos().distance_to(h.grab_pos()), h.grab_pos().distance_to(h.fire_pos()), h.leap_pos().distance_to(h.fire_pos()), h.leap_pos().distance_to(h.grab_pos())].min()
		touch(id, h.dash_pos(), true)
		game._physics_process(0.016)
		var dashed: bool = r.events.any(func(e): return e.e == "dash" and e.p == 0)
		touch(id, h.dash_pos(), false)
		for n in 40: game._physics_process(0.016)
		touch(id, h.grab_pos(), true)
		game._physics_process(0.016)
		var grabbed: bool = r.players[0].grab > 0
		touch(id, h.grab_pos(), false)
		for n in 60: game._physics_process(0.016)
		r._stand(0, -3000, 45000)                     # завис за левым краем, ядро осталось на плите
		r.players[0].core = -1
		r.players[0].stun = 0
		r.cores[0].state = Weight.LIE
		r.cores[0].x = 35000
		r.cores[0].y = 45000
		game._physics_process(0.016)
		var hung: bool = r.players[0].fall > 0
		touch(id, Vector2(h.pad.size.x * 0.72, 120), true)       # не в кнопку, а просто в правую половину
		for n in 40:
			game._physics_process(0.016)
			if r.players[0].saves > 0: break
		touch(id, Vector2(h.pad.size.x * 0.72, 120), false)
		var chain: int = r.players[0].saves
		for n in 160: game._physics_process(0.016)
		r._stand(0, -3000, 45000)                     # а теперь ядра на плите нет: то же касание делает рывок к плите
		r.players[0].core = -1
		r.cores[0].by = 1
		r.cores[0].state = Weight.HOME
		game._physics_process(0.016)
		touch(id, Vector2(h.pad.size.x * 0.72, 120), true)
		for n in 16: game._physics_process(0.016)
		touch(id, Vector2(h.pad.size.x * 0.72, 120), false)
		ok("палец №%d: без ядра тем же касанием спасает рывок" % id, r.players[0].saves == chain + 1 and r.players[0].x > Weight.U, [r.players[0].saves, r.players[0].x])
		ok("палец №%d: рывок, отбор, спасение касанием в любом месте справа; кнопки не слиплись" % id, dashed and grabbed and hung and chain == 1 and spread > 100, [dashed, grabbed, hung, chain, spread])
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit(bad)
