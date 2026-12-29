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
func catch_(by := 0) -> Weight:
	game.start(0)
	game.wait = 0
	var z: Weight = game.sim
	z.sweep()
	for x in Weight.W: z.cells[4 * Weight.W + x] = Weight.FREE      # на одной из карт тут колонна
	for i in 4:
		z.players[i].x = [55000, 85000, 15000, 135000][i]
		z.players[i].y = [45000, 45000, 85000, 85000][i]
		z.cores[i].x = z.players[i].x
		z.cores[i].y = z.players[i].y
	var q := z.players[1 - by]
	var c := z.cores[by]
	var way := 1 if by == 0 else -1
	c.x = q.x - 9000 * way                             # вплотную: сосед бродит и не успеет сойти
	c.y = q.y
	c.ang = 0 if by == 0 else Weight.N / 2
	c.state = Weight.FLY
	c.power = 1
	c.left = 20000
	z._speed(c, 380)
	return z

func until_(f: Callable) -> bool:
	for n in 40:
		if f.call(): return true
		game._physics_process(0.016)
	return f.call()

func _initialize() -> void:
	game = load("res://weight/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ladder.keep = false
	game.set_physics_process(false)                    # тики считаем сами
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
	# швырок: та же кнопка, враг уже на цепи
	for id: int in [2, -1550254330]:
		var z := catch_()
		var c2: Vector2 = game.hud.fire_pos()
		var got: bool = until_(func(): return z.players[0].prey == 1)
		touch(id, c2, true)
		for n in 5:
			drag(id, c2 + Vector2(-18 * (n + 1), 0))
			game._physics_process(0.016)
		for n in 15: game._physics_process(0.016)
		var held: bool = z.players[0].prey == 1 and z.players[0].aim == Weight.N / 2
		touch(id, c2 + Vector2(-90, 0), false)
		var out := []
		for n in 3:
			game._physics_process(0.016)
			out += z.events.filter(func(e): return e.e == "sling")
		ok("швырок пальцем №%d" % id, got and held and out.size() == 1 and out[0].a == Weight.N / 2, [got, held, out])
	var z := catch_()                                  # вернул палец в середину: передумал
	var got2: bool = until_(func(): return z.players[0].prey == 1)
	var c3: Vector2 = game.hud.fire_pos()
	touch(2, c3, true)
	for x in [-60, -90, -30, 0]:
		drag(2, c3 + Vector2(x, 0))
		game._physics_process(0.016)
	touch(2, c3, false)
	game._physics_process(0.016)
	ok("палец вернулся в середину: врага отпустил без швырка", got2 and z.players[0].prey < 0 and z.players[1].sling == 0 and z.players[1].grip < 0, [z.players[0].prey, z.players[1].sling])
	z = catch_(1)                                      # теперь на цепи я: тап рвёт цепь
	var tied: bool = until_(func(): return z.players[0].grip == 1)
	for n in 14: game._physics_process(0.016)
	touch(2, c3, true)
	game._physics_process(0.016)
	touch(2, c3, false)
	for n in 20: game._physics_process(0.016)
	ok("меня зацепили: коротким тапом вырвался", tied and z.players[0].grip < 0 and z.players[0].sling == 0, [tied, z.players[0].grip])
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit(bad)
