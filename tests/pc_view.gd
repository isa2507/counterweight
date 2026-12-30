extends SceneTree
## Картинка боя на компьютере: камера по V, поле целиком, предупреждение об ядре за краем экрана, спокойный режим.
## godot --headless --fixed-fps 60 -s tests/pc_view.gd -- --fake={} --feed=
var bad := 0
var g: Node
func ok(what: String, yes: bool, info: Variant = "") -> void:
	if not yes: bad += 1
	print(("  да  " if yes else "  НЕТ ") + what + ("" if yes else "  <- %s" % [info]))

## Игра читает webp сама, поэтому импорт обязан оставлять их файлами: иначе в проекте всё есть, а в готовой программе нет.
var lost: Array[String] = []
func pictures(dir: String) -> void:
	for d in DirAccess.get_directories_at(dir): pictures(dir + "/" + d)
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".webp") and not FileAccess.get_file_as_string(dir + "/" + f + ".import").contains('importer="keep"'): lost.append(f)

func key(k: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = true
	g.hud._input(e)
func frames(n: int) -> void: for i in n: await process_frame

func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	pictures("res://assets/weight")
	ok("все картинки игры попадут в сборку", lost.is_empty(), lost)
	edge()
	root.size = Vector2i(1280, 720)
	g = load("res://weight/main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.ladder.keep = false
	g.hud.menu.sfx_on = false
	g.hud.menu.music_on = false
	g.hud.desk = true
	g.start(2)
	g.wait = 0
	g.set_physics_process(false)
	g.hud.desk = true
	g.hud.active = true
	g.view.tactical = true
	await frames(6)
	ok("бой начинается вблизи, камера едет за бойцом", g.view.close_camera and g.view.roams())
	key(KEY_V)
	ok("V показывает всю арену", not g.view.close_camera and not g.view.roams())
	for n in 120: g.view._process(0.016)
	var box: Rect2 = g.view._combat_box()
	var a: Vector2 = g.view.on_screen(Vector2.ZERO)
	var b: Vector2 = g.view.on_screen(Vector2(g.sim.W, g.sim.H))
	ok("поле помещается целиком и не лезет под часы и кнопки", box.has_point(a) and box.has_point(b), [box, a, b])
	key(KEY_V)
	ok("V возвращает крупный план", g.view.close_camera and g.view.roams())
	g.hud.menu.open("pause")
	key(KEY_V)
	ok("в меню V камеру не трогает", g.view.close_camera)
	g.hud.menu.close()
	g.start(2, true)
	await frames(5)
	key(KEY_V)
	ok("«Выбей с арены» всегда видно целиком", not g.view.roams() and g.view.close_camera)
	g.start(4)
	await frames(5)
	ok("дуэль тоже", not g.view.roams())
	g.queue_free()
	await process_frame
	print("ИТОГ: " + ("всё прошло" if bad == 0 else "ошибок %d" % bad))
	quit(mini(bad, 1))

func shoot(s: Weight, id: int, x: int, y: int, ang: int) -> Weight.Core:
	var c := s.cores[id]
	c.x = x
	c.y = y
	c.ang = ang
	c.power = 1
	c.heat = s.rules.steps[0]
	c.state = Weight.FLY
	c.left = 78000
	s._speed(c, s.rules.fly[0])
	return c

## Ядро летит из-за края экрана: стрелка есть, только если оно и правда долетит.
func edge() -> void:
	var s := Weight.new({"desktop": true, "big": 1, "seed": 31})
	s.cells.fill(Weight.FREE)
	var p := s.players[0]
	p.x = 100000
	p.y = 65000
	p.safe = 0
	var v := WeightView.new()
	v.sim = s
	v.tactical = true
	var c := shoot(s, 1, p.x + 50000, p.y, Weight.N / 2)
	v.cur = v._where()
	v.prev = v.cur
	var seen := Rect2(8.5, 5.0, 3.0, 3.0)
	var clear := v.offscreen_threat(p, seen)
	s.cells[s.cell(p.x + 25000, p.y)] = Weight.CRATE
	var crate := v.offscreen_threat(p, seen)
	ok("из-за края летит ядро - стрелка, застрянет в ящике - нет", clear == 1 and crate < 0, [clear, crate])
	s.cells.fill(Weight.FREE)
	c.x = p.x + 12000
	var d := shoot(s, 2, p.x - 50000, p.y, 0)
	v.cur = v._where()
	v.prev = v.cur
	ok("видимое ядро не заслоняет второе, за краем", v.offscreen_threat(p, seen) == 2, v.offscreen_threat(p, seen))
	d.vx = -absi(d.vx)
	ok("улетающее не пугает", v.offscreen_threat(p, seen) < 0)
	d.vx = absi(d.vx)
	var was := var_to_str([s.tick, s.dice, p.hp, d.x, d.y, d.left, s.events])
	for n in 12: v.offscreen_threat(p, seen)
	ok("стрелка только смотрит, бой не меняет", was == var_to_str([s.tick, s.dice, p.hp, d.x, d.y, d.left, s.events]))
	v.clock = 0.11
	v.reduce_flashes = false
	var beat := v.pulse(16.0)
	v.reduce_flashes = true
	ok("спокойный режим гасит мигание", not is_equal_approx(beat, 0.0) and v.pulse(16.0) == 0.0)
	v.abyss.free()
	v.floor_.free()
	v.world.free()
	v.free()
