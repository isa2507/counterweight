extends SceneTree
## Мышь и клавиатура в настоящей сцене. godot --headless -s tests/weight_mouse.gd
var game: Node
var bad := 0
func ok(what: String, yes: bool, info = "") -> void:
	if not yes: bad += 1
	print(("  да  " if yes else "  НЕТ ") + what + ("" if yes else " %s" % [info]))

func click(b: MouseButton, on: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = on
	e.position = game.hud.mouse
	game.hud._input(e)

func point(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	game.hud._input(e)

func key(k: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = true
	game.hud._input(e)

func run(n: int) -> void:
	for i in n: game._physics_process(0.016)

func fresh(ring := false) -> Weight:
	seed(4)
	game.start(2, ring)
	game.wait = 0
	var z: Weight = game.sim
	for i in range(1, z.PLAYERS): game.bots[i].calm = true
	z.cells.fill(Weight.FREE)
	# Input assertions are independent of the now-rotating PC FFA spawn.
	# Center the fighter so a quick click cannot bounce at a random board edge.
	z.players[0].x = z.W*Weight.U/2
	z.players[0].y = z.H*Weight.U/2
	game.hud.spot = Vector2(600, 360)
	run(3)
	return z

func _init() -> void: _run.call_deferred()
func _run() -> void:
	game = load("res://weight/main.tscn").instantiate()
	root.add_child(game)
	game.ladder.keep = false
	game.hud.menu.sfx_on=false;game.hud.menu.music_on=false
	for deg: int in [0, 37, 90, 200, 315]:
		var z := fresh()
		point(Vector2(600, 360) + Vector2.from_angle(deg_to_rad(deg)) * 200)
		click(MOUSE_BUTTON_LEFT, true)
		run(40)
		var held: bool = z.players[0].core == 0
		click(MOUSE_BUTTON_LEFT, false)
		run(2)
		var off: float = absf(Weight.turn(z.cores[0].ang - deg * Weight.N / 360)) * 360.0 / Weight.N
		ok("бросок летит в курсор, %d°" % deg, held and z.cores[0].state == Weight.FLY and off < 1.0, [held, z.cores[0].state, off])
	var z := fresh()
	point(Vector2(800, 560))                         # боец стоит у верхнего борта: вверх ядро сразу отскочит
	click(MOUSE_BUTTON_LEFT, true)
	click(MOUSE_BUTTON_LEFT, false)
	run(20)
	ok("быстрый щелчок бросает в курсор, а не в ближайшего", z.players[0].throws == 1 and absf(Weight.turn(z.cores[0].ang - Weight.N / 8)) < 12, [z.players[0].throws, z.cores[0].ang])
	z = fresh()
	click(MOUSE_BUTTON_LEFT, true)
	run(30)
	click(MOUSE_BUTTON_RIGHT, true)
	run(3)
	ok("правая кнопка во время замаха: бросок отменён, блок поднят", z.players[0].throws == 0 and z.players[0].core < 0 and z.players[0].grab > 0, [z.players[0].throws, z.players[0].core, z.players[0].grab])
	z = fresh()
	point(Vector2(600, 700))
	click(MOUSE_BUTTON_RIGHT, true)
	run(1)
	ok("правая кнопка: отбор лицом к курсору", z.players[0].grab > 0 and absf(Weight.turn(z.players[0].face - Weight.N / 4)) < 12, [z.players[0].grab, z.players[0].face])
	z = fresh()
	key(KEY_SPACE)
	run(1)
	ok("пробел: рывок", z.players[0].dash > 0, z.players[0].dash)
	z = fresh()
	z.cores[0].state = Weight.LIE
	z.cores[0].by = 0
	z.cores[0].t = 200
	z.cores[0].x = z.players[0].x + (40000 if z.players[0].x < 75000 else -40000)
	z.cores[0].y = z.players[0].y
	key(KEY_E)
	run(1)
	ok("E: к ядру", z.players[0].pull > 0, z.players[0].pull)
	z = fresh()
	key(KEY_ESCAPE)
	var t := z.tick
	run(10)
	ok("Esc: пауза", game.paused and z.tick == t)
	key(KEY_ESCAPE)
	run(40)
	ok("Esc ещё раз: бой идёт", not game.paused and z.tick > t)
	ok("подсказки говорят про мышь", game.hud._keys("Зажми БРОСОК, тяни палец туда, куда бить, и отпусти").begins_with("Зажми левую"))
	var e := InputEventScreenTouch.new()
	e.index = 1
	e.position = game.hud.dash_pos()
	e.pressed = true
	game.hud._input(e)
	run(1)
	ok("коснулся экрана: вернулись кнопки телефона", not game.hud.desk and z.players[0].dash > 0, [game.hud.desk, z.players[0].dash])
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit(mini(bad, 1))
