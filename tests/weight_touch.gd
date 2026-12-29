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
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit(bad)
