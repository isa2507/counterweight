extends SceneTree
## Проверка меню настоящей сцены без записи прогресса.
## godot --headless -s tests/weight_home.gd -- '--fake={"points":0}'

var game: Node
var menu: WeightMenu
var errors := 0
var clicks := 0

func check(condition: bool, message: String) -> bool:
	if not condition:
		errors += 1
		printerr("Ошибка меню %s, %s — %s" % [menu.size, menu.screen, message])
	return condition

func redraw() -> void:
	# Пропускаем защиту от случайного нажатия сразу после перехода.
	menu.t = 1.0
	menu.queue_redraw()
	await process_frame
	await process_frame

func layout(screen: String) -> bool:
	if not check(menu.visible and menu.screen == screen, "ожидался экран " + screen): return false
	var viewport := Rect2(Vector2.ZERO, menu.size)
	for i in menu.areas.size():
		var area: Rect2 = menu.areas[i][0]
		var action: String = menu.areas[i][1]
		check(area.has_area() and viewport.encloses(area), "кнопка за краем " + action)
		for j in i:
			check(not area.intersects(menu.areas[j][0]), "перекрытие %s и %s" % [action, menu.areas[j][1]])
	return true

func tap(action: String) -> bool:
	for item: Array in menu.areas:
		if item[1] != action: continue
		var target: Rect2 = item[0]
		for pressed in [true, false]:
			var e := InputEventScreenTouch.new()
			e.position = target.get_center()
			e.index = 3
			e.pressed = pressed
			menu._gui_input(e)
		clicks += 1
		await redraw()
		return true
	return check(false, "нет кнопки " + action)

func play(action: String, mode: int) -> void:
	if not await tap(action): return
	if not check(game.mode == mode and game.hud.active and not menu.visible, "переход в режим %d" % mode): return
	game._pause()
	await redraw()
	if not layout("pause") or not await tap("quit"): return
	if mode == 1:
		if not layout("result") or not await tap("home"): return
	layout("home")

func exercise(width: int) -> void:
	game = load("res://weight/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.ladder.keep = false
	menu = game.hud.menu
	menu.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	menu.size = Vector2(width, 720)
	await redraw()
	check(menu.size == Vector2(width, 720), "неверный размер")
	if not layout("home"): return
	for idx in 3:
		if not await tap("slot_" + str(idx)) or not layout("home"): return
		if not await tap("wear_0") or not layout("home"): return
		check(menu.slot == -1, "Выбор предмета не закрылся")
	for screen in ["looks", "settings", "rivals", "league"]:
		if not await tap(screen): continue
		if not layout(screen) or not await tap("back") or not layout("home"): return
	if await tap("free") and layout("free"):
		await play("play_free", 2)
	await play("drill", 0)
	await play("fight", 1)
	if await tap("rivals") and layout("rivals"):
		await play("fight", 1)
	var record: String = game.ladder.pack()
	for n in 5:
		if not await tap("version"): return
		check(menu.master == (n == 4), "мастерская после %d нажатий" % (n + 1))
	if await tap("lab") and layout("lab"):
		await tap("lab_league")
		if await tap("lab_out") and layout("home"):
			check(game.ladder.pack() == record, "мастерская изменила прогресс")
	check(not game.ladder.keep, "запись прогресса включена")

func _initialize() -> void:
	for width in [1280, 1560]:
		await exercise(width)
		for child in game.get_children():
			if child is AudioStreamPlayer: child.stop()
		await create_timer(0.25).timeout
		game.queue_free()
		await process_frame
	print("Меню 1280 × 720 и 1560 × 720. Нажатий %d, ошибок %d" % [clicks, errors])
	quit(1 if errors else 0)
