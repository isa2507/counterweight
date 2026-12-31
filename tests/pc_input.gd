extends SceneTree
## Мышь, клавиши и геймпад в настоящей сцене: godot --headless --fixed-fps 60 -s tests/pc_input.gd -- --fake={} --feed=
var g: Node
var bad := 0
func ok(what: String, yes: bool, info: Variant = "") -> void:
	if not yes: bad += 1
	print(("  да  " if yes else "  НЕТ ") + what + ("" if yes else "  <- %s" % [info]))

func send(e: InputEvent) -> void: g.hud._input(e)
func mouse(b: MouseButton, on: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = on
	e.position = g.hud.mouse
	send(e)
func point(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	send(e)
func key(k: Key, on := true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = on
	send(e)
func axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	send(e)
func pad(b: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = true
	send(e)
func run(n: int) -> void: for i in n: g._physics_process(1.0 / 60)

## Пустая арена, боец посередине экрана, соперники стоят и неуязвимы.
func fresh(ring := false) -> Weight:
	g.hud._switch_gamepad(false)
	g.start(2, ring)
	g.wait = 0
	g.hud.desk = true
	var s: Weight = g.sim
	s.cells.fill(Weight.FREE)
	for i in range(1, s.PLAYERS):
		g.bots[i].calm = true
		s.players[i].safe = 99999
	s.players[0].x = s.W * Weight.U / 2
	s.players[0].y = s.H * Weight.U / 2
	g.hud.spot = Vector2(600, 360)
	point(Vector2(900, 360))
	run(2)
	return s
func threat(s: Weight, power: int, soon: int) -> void:      # ядро первого летит в бойца справа
	var c := s.cores[1]
	c.power = power
	c.heat = s.rules.steps[power - 1]
	c.state = Weight.FLY
	c.by = 1
	c.left = 200000
	c.bounces = 0
	c.ang = Weight.N / 2
	s._speed(c, s.rules.fly[power - 1])
	c.x = s.players[0].x + Weight.CR + Weight.PR + absi(c.vx) * soon
	c.y = s.players[0].y

func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	g = load("res://weight/main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.ladder.keep = false
	g.set_physics_process(false)
	g.hud.menu.sfx_on = false
	g.hud.menu.music_on = false
	var s := fresh()
	ok("бой на компьютере идёт по правилам компьютера", s.pc)
	# между двумя тиками уместились и нажатие, и отпускание
	point(Vector2(600, 600))
	mouse(MOUSE_BUTTON_LEFT, true)
	mouse(MOUSE_BUTTON_LEFT, false)
	point(Vector2(100, 360))
	run(14)
	ok("молниеносный щелчок не теряется и летит туда, где щёлкнули", s.players[0].throws == 1 and absi(Weight.turn(s.cores[0].ang - Weight.Q)) < 8, [s.players[0].throws, s.cores[0].ang])
	# умная правая кнопка
	s = fresh()
	mouse(MOUSE_BUTTON_LEFT, true)
	run(20)
	mouse(MOUSE_BUTTON_RIGHT, true)
	run(2)
	ok("ПКМ при замахе: замах брошен, блок поднят", s.players[0].core < 0 and s.players[0].grab > 0, [s.players[0].core, s.players[0].grab])
	run(40)
	ok("держишь ПКМ - блок стоит", s.players[0].grab > 0, s.players[0].grab)
	mouse(MOUSE_BUTTON_RIGHT, false)
	run(2)
	ok("отпустил - опустился, без расплаты", s.players[0].grab == 0 and s.players[0].open == 0, [s.players[0].grab, s.players[0].open])
	run(20)
	ok("и сама собой раскрутка не начинается", s.players[0].core < 0 and s.players[0].throws == 0, s.players[0].core)
	for q: Array in [["ПКМ", func(on: bool) -> void: mouse(MOUSE_BUTTON_RIGHT, on)], ["Q", func(on: bool) -> void: key(KEY_Q, on)]]:
		s = fresh()
		mouse(MOUSE_BUTTON_LEFT, true)
		run(20)
		threat(s, 1, 3)
		q[1].call(true)
		run(6)
		ok("%s в последний миг: ядро поймано" % q[0], s.players[0].core == 1 and s.players[0].hp == int(s.rules.hp), [s.players[0].core, s.players[0].hp, s.players[0].grab])
		mouse(MOUSE_BUTTON_LEFT, false)
		q[1].call(false)
		run(3)
		ok("%s: само пойманное не улетает" % q[0], s.players[0].core == 1, s.players[0].core)
		mouse(MOUSE_BUTTON_LEFT, true)
		mouse(MOUSE_BUTTON_LEFT, false)
		run(3)
		ok("%s: щёлкнул ЛКМ - пойманное летит назад" % q[0], s.cores[1].by == 0 and s.cores[1].state == Weight.FLY and absi(Weight.turn(s.cores[1].ang)) < 12, [s.cores[1].by, s.cores[1].state, s.cores[1].ang])
	for k: Key in [KEY_SPACE, KEY_SHIFT]:
		s = fresh()
		key(k)
		run(1)
		ok("%s: рывок к курсору" % OS.get_keycode_string(k), s.players[0].dash > 0 and s.players[0].dx > 0, s.players[0].dash)
	s = fresh()
	point(Vector2(600, 100))
	run(3)
	ok("боец смотрит на курсор, даже когда стоит", absi(Weight.turn(s.players[0].face - 3 * Weight.Q)) < 12, s.players[0].face)
	# геймпад
	s = fresh()
	axis(JOY_AXIS_LEFT_X, 0.1)
	ok("дрожь стика не отнимает мышь", not g.hud.gamepad_mode)
	axis(JOY_AXIS_LEFT_X, 0.9)
	run(8)
	ok("левый стик ведёт бойца", g.hud.gamepad_mode and s.players[0].vx > 0, s.players[0].vx)
	axis(JOY_AXIS_LEFT_X, 0.0)
	axis(JOY_AXIS_RIGHT_X, 0.0)
	axis(JOY_AXIS_RIGHT_Y, 1.0)
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	run(20)
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	axis(JOY_AXIS_RIGHT_Y, 0.0)
	run(2)
	ok("RT: бросок по правому стику", s.players[0].throws == 1 and absi(Weight.turn(s.cores[0].ang - Weight.Q)) < 12, [s.players[0].throws, s.cores[0].ang])
	pad(JOY_BUTTON_A)
	run(1)
	ok("A: рывок сразу после броска", s.players[0].dash > 0, s.players[0].dash)
	s = fresh()
	axis(JOY_AXIS_RIGHT_X, 1.0)
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	run(20)
	threat(s, 1, 3)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	run(6)
	ok("RB при замахе и летящем ядре: отбор", s.players[0].core == 1, s.players[0].core)
	# способность: зажал F - целится, отпустил - сработала
	for w: Array in [[Trick.FIRE, "Огненный шар"], [Trick.HOOK, "Гарпун"]]:
		s = fresh()
		s.players[0].trick = w[0]; s.players[0].uses = 3
		key(KEY_F)
		run(20)
		g._process(0.016)
		ok("%s: пока F зажата, только прицел" % w[1], s.players[0].uses == 3 and not g.view.magic.plan.is_empty(), [s.players[0].uses, g.view.magic.plan])
		key(KEY_F, false)
		run(2)
		g._process(0.016)
		ok("%s: отпустил - сработало" % w[1], s.players[0].uses == 2 and s.players[0].casting > 0 and g.view.magic.plan.is_empty(), [s.players[0].uses, s.players[0].casting])
	s = fresh()
	s.players[0].trick = Trick.FIRE; s.players[0].uses = 3
	key(KEY_F)
	run(5)
	mouse(MOUSE_BUTTON_RIGHT, true)
	run(2)
	key(KEY_F, false)
	run(3)
	mouse(MOUSE_BUTTON_RIGHT, false)
	ok("правая кнопка отменяет прицел способности", s.players[0].uses == 3, s.players[0].uses)
	s = fresh()
	s.players[0].trick = Trick.MIRROR; s.players[0].uses = 3
	key(KEY_F)
	run(1)
	ok("Зеркало - сразу по нажатию", s.players[0].mirror > 0, s.players[0].mirror)
	key(KEY_F, false)
	# второй режим живёт по старым правилам, но мышь работает
	s = fresh(true)
	ok("«Выбей с арены»: правила прежние", not s.pc and g.knock)
	key(KEY_SPACE)
	run(1)
	ok("«Выбей с арены»: пробел работает", s.players[0].dash > 0, s.players[0].dash)
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	g.queue_free()
	await process_frame
	quit(mini(bad, 1))
