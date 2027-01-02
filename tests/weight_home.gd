extends SceneTree
## Меню настоящей сцены: обходит все экраны мышью, пальцем и клавишами. Прогресс не записывается.
## Ловит кнопки за краем, наложения кнопок и надписей, обрезанный текст, тупики и потерянные настройки.
## godot --headless -s tests/weight_home.gd -- '--fake={}'

const SIZES := [Vector2(1280, 720), Vector2(1706, 720), Vector2(1280, 960)]      # 16:9, широкий, 4:3
const OLD := {"points": 288, "rank": 4, "fights": 41, "wins": 9, "best_streak": 3, "taken": [5, 2, 1, 5, 0, 3, 0, 0], "arena": 1, "next": [4, 1, 2], "foe": 4, "core": 1, "metal": 1, "helm": 1, "skins": ["suit_2", "cloth_1"], "chests": 3, "duel_book": [1, 3, 1, 3, 22, 14, 2, 5, 0, 0, 0, 0], "drill": true, "dash": true, "eight": true}
const TOP := {"points": 1500, "rank": 9, "fights": 1412, "wins": 319, "best_streak": 13, "taken": [5, 5, 5, 5, 5, 5, 5, 5], "arena": 3, "next": [7, 6, 5], "foe": -1, "coins": 12480, "hero": 6, "ball": 3, "skins": ["hero_6", "hero_3"], "chests": 143, "duel_book": [5, 0, 7, 4, 322, 214, 12, 15, 7, 11, 0, 0], "drill": true, "dash": true, "eight": true}
var game: Node
var menu: WeightMenu
var errors := 0
var clicks := 0
var words := 0
var seen := {}

func check(condition: bool, message: String) -> bool:
	if not condition:
		errors += 1
		if errors < 60: print("  НЕТ %s, %s: %s" % [menu.size, menu.screen, message])
	return condition

func redraw() -> void:
	menu.t = 5.0                         # мимо защиты от случайного нажатия и мимо счёта очков
	menu.queue_redraw()
	await process_frame
	await process_frame

func layout(screen: String) -> bool:
	if not check(menu.visible and menu.screen == screen, "ожидался экран " + screen): return false
	seen[screen] = true
	var room := Rect2(Vector2.ZERO, menu.size)
	for i in menu.areas.size():
		var area: Rect2 = menu.areas[i][0]
		var action: String = menu.areas[i][1]
		check(area.has_area() and room.encloses(area), "кнопка за краем: " + action)
		check(area.size.x >= 34 and area.size.y >= 34, "кнопка мала: " + action)
		for j in i:
			check(not area.grow(-0.5).intersects(menu.areas[j][0]), "кнопки перекрылись: %s и %s" % [action, menu.areas[j][1]])
	check(menu.text_bounds.size() > 1, "на экране нет надписей")
	words += menu.text_bounds.size()
	for i in menu.text_bounds.size():
		var one: Dictionary = menu.text_bounds[i]
		var box: Rect2 = one.bounds
		check(room.encloses(box), "надпись за краем: " + one.text)
		check(one.width <= 0.0 or one.bounds.size.x <= one.width + 1.0, "надпись не влезла: " + one.text)
		check(one.size >= one.preferred * 0.74, "надпись сжата вчетверо: %s, %d вместо %d" % [one.text, one.size, one.preferred])
		for j in i:
			var other: Dictionary = menu.text_bounds[j]
			check(not box.intersects(other.bounds), "надписи налезли: «%s» и «%s»" % [one.text, other.text])
	return true

func has(action: String) -> bool: return menu.areas.any(func(a: Array) -> bool: return a[1] == action)

func tap(action: String, how := 0) -> bool:
	for item: Array in menu.areas:
		if item[1] != action: continue
		for pressed: bool in [true, false]:
			var e: InputEvent
			if how == 0:
				var m := InputEventMouseButton.new()
				m.button_index = MOUSE_BUTTON_LEFT
				m.position = item[0].get_center()
				m.pressed = pressed
				e = m
			else:
				var f := InputEventScreenTouch.new()
				f.position = item[0].get_center()
				f.index = 3
				f.pressed = pressed
				e = f
			menu._gui_input(e)
		check((menu._at() == Vector2.INF) == (how != 0), "палец поднят, а строка под ним горит")
		clicks += 1
		await redraw()
		return true
	return check(false, "нет кнопки " + action)

func key(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	menu._unhandled_key_input(e)
	await redraw()

## Каждая кнопка экрана достижима и табом, и стрелками.
func reach() -> void:
	var all := {}
	for a: Array in menu.areas: if a[1] != "version": all[a[1]] = true
	var pick: int = menu.pick
	menu.keyboard_action = ""
	await key(KEY_TAB)
	var found := {}
	for i in all.size():
		found[menu.keyboard_action] = true
		if menu.pick != pick:                      # строка под стрелкой сразу выбирается, от этого на листе другие кнопки
			menu.pick = pick
			await redraw()
		await key(KEY_TAB)
	check(found.size() == all.size(), "табом видно %d из %d" % [found.size(), all.size()])
	var queue := [menu.keyboard_action]
	found = {menu.keyboard_action: true}
	while not queue.is_empty():
		var from: String = queue.pop_front()
		for k: Key in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
			if menu.pick != pick:
				menu.pick = pick
				await redraw()
			menu.keyboard_action = from
			await key(k)
			if not found.has(menu.keyboard_action):
				found[menu.keyboard_action] = true
				queue.append(menu.keyboard_action)
	check(found.size() == all.size(), "стрелками видно %d из %d: нет %s" % [found.size(), all.size(), all.keys().filter(func(q: String) -> bool: return not found.has(q))])
	menu.pick = pick
	menu.keyboard_action = ""
	await redraw()

## Бой начался, пауза, выход. Возвращает к главному экрану.
func play(action: String, mode: int, how := 0) -> void:
	if not await tap(action, how): return
	if not check(game.mode == mode and game.hud.active and not menu.visible, "%s: бой не начался, режим %d" % [action, game.mode]): return
	game._pause()
	await redraw()
	if not layout("pause"): return
	await reach()
	await tap("settings")
	if layout("settings"): await tap("back")
	layout("pause")
	await key(KEY_ESCAPE)                 # из паузы Esc разбирает WeightHud, меню его не трогает
	layout("pause")
	await tap("quit")
	if mode == 1 or mode == 4:
		if layout("result"):
			await reach()
			await tap("home")
			if menu.screen == "rise" and layout("rise"):      # ушёл раньше полосы: новую ступень показали всё равно
				await tap("risen")
				await tap("home")
	layout("home")

## Туториал: каждый урок открывается и помещается, «Попробовать» уводит в пробу и возвращает к тому же уроку.
func lessons(full: bool) -> void:
	var all := WeightLessons.all()
	await tap("school")
	if not layout("school"): return
	await reach()
	for part in WeightSchool.CHAPTERS.size():
		await tap("chapter_%d" % part)
		for n in all.size():
			if all[n].part != part: continue
			await tap("topic_%d" % n)
			layout("school")
			check(menu.school.lesson.id == all[n].id and has("try_" + str(all[n].id)), "открылся не тот урок: " + all[n].name)
			for take: Dictionary in all[n].takes:
				for m: Array in take.marks: check(WeightMenu.BLACK.get_string_size(m[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 29).x < menu.X1 - menu.X0 - 262.0 - 30.0, "подпись не влезла: " + m[1])
			check(WeightMenu.SOFIA.get_multiline_string_size(all[n].say, HORIZONTAL_ALIGNMENT_LEFT, menu.X1 - menu.X0, 22).y < 27.0 * 3.2, "объяснение длиннее трёх строк: " + all[n].name)
	var n := all.size() - 1 if full else 2
	await tap("chapter_%d" % all[n].part)
	await tap("topic_%d" % n)
	await tap("try_" + str(all[n].id))
	if not check(game.mode == 0 and game.practice != null and game.sim.PLAYERS == 2 and game.hud.active, "проба не началась"): return
	game._pause()
	await redraw()
	if not layout("pause"): return
	check(has("to_school") and has("retry_practice") and has("resume") and not has("quit"), "на паузе пробы не те кнопки")
	await reach()
	await tap("settings")
	await tap("back")
	layout("pause")
	await tap("to_school")
	if not layout("school"): return
	check(menu.topic == n, "вернулись не к тому уроку")
	# отработал: галочка и выбор, что дальше
	await tap("try_" + str(all[n].id))
	game.practice.got = game.practice.need() - 1
	game.practice.step = game.practice.task.steps.size()
	game.practice.pend = 99
	game.wait = 0
	for i in 140:
		game._physics_process(0.0)
		if game.paused: break
	await redraw()
	if not layout("pause"): return
	check(game.ladder.taught.has(all[n].id), "урок не записан")
	check(has("next_school") and has("retry_practice") and has("to_school") and not has("resume"), "после урока не те кнопки")
	await reach()
	await tap("next_school")
	if not layout("school"): return
	check(menu.topic == mini(n + 1, all.size() - 1), "следующий урок не открылся")
	await tap("play")

func walk(size: Vector2, book: Dictionary) -> void:
	game = load("res://weight/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.ladder.keep = false
	var copy := book.duplicate(true)      # константы только для чтения, а лестница их меняет
	for k: String in copy: game.ladder.set(k, copy[k])
	menu = game.hud.menu
	menu.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	menu.size = size
	menu.audit_text = true
	menu.calm = false
	await redraw()
	check(menu.size == size, "неверный размер")
	if not layout("home"): return
	await reach()
	if book.is_empty():                   # новичок: сперва урок, потом первый зал кампании, и только потом бои за очки
		check(game.ladder.raw() and not game.ladder.ranked(), "новичка не ведут в первый урок")
		game.ladder.drill = true
		await redraw()
		if not layout("home"): return
		await reach()
		await tap("fight")
		if not layout("campaign"): return
		await reach()
		menu.open("home")
		game.ladder.deep = 1
		await redraw()
		if not layout("home"): return
	# режимы: выбранный сразу печатается на главном листе
	for n in WeightMenu.MODES.size():
		if n == 2:
			await tap("modes")
			if not layout("home"): return
			check(menu.pick == 2 and has("back"), "другие режимы не открылись")
		await tap("mode_%d" % n)
		if not layout("home"): return
		check(menu.pick == n and has(menu._fight()), "режим %d не выбрался" % n)
		await reach()
		var steps := 0
		for step: String in ["power_1", "power_2", "tour_1", "tour_1", "tour_1", "tour_1", "tour_1", "tour_2", "lesson_1", "lesson_1", "lesson_2"]:
			if has(step):
				steps += 1
				await tap(step)
				layout("home")
				check(menu.tour == 0 or game.ladder.has_arena(menu.tour - 1), "выбрана закрытая арена")
		check((steps > 0) == (n >= 2), "режим %d: переключателей нажато %d" % [n, steps])
	await tap("back")
	if not layout("home"): return
	check(menu.pick == 0 and has("campaign"), "назад не вернул к списку")
	await tap("modes")
	await tap("play")
	if not layout("home"): return
	check(menu.pick == 0, "«Играть» не вернул к списку")
	await lessons(book.is_empty())
	if not layout("home"): return
	# боец
	await tap("looks")
	for p in WeightMenu.PART.size():
		await tap("part_%d" % p)
		if not layout("looks"): return
		await reach()
		for i in [8, 8, 22, Dance.COUNT][p]:
			var had: int = game.ladder.get(WeightMenu.PART[p])
			await tap("wear_%d" % i, i % 2)
			layout("looks" if game.ladder.call("has_" + WeightMenu.PART[p], i) else "shop")
			var now: int = game.ladder.get(WeightMenu.PART[p])
			check(now == (i if game.ladder.call("has_" + WeightMenu.PART[p], i) else had), "наделось не то: %d" % i)
			if not game.ladder.call("has_" + WeightMenu.PART[p], i):
				check(menu._shown() == i and menu.shelf == [0, 0, 1, 3][p] and layout("shop"), "за закрытым не открылся магазин")
				await tap("looks")
				await tap("part_%d" % p)
	await tap("play")
	# магазин: не хватает, покупка, надеть
	var purse: int = game.ladder.coins
	var own_: Array = game.ladder.skins.duplicate()
	var put_ := [game.ladder.hero, game.ladder.ball]
	await tap("shop")
	await tap("shelf_0")
	if not layout("shop"): return
	await reach()
	game.ladder.coins = 410
	for i in 8:
		await tap("card_%d" % i)
		layout("shop")
		var had: int = game.ladder.coins
		if has("buy"):
			await tap("buy")
			check(game.ladder.bought(i) and game.ladder.coins == had - Heroes.price(i) and game.ladder.hero == i and game.ladder.ball == i, "куплено не то: %d" % i)
			game.ladder.coins = 410 if i < 6 else 12
		elif has("put_on"):
			await tap("put_on")
			check(game.ladder.hero == i and game.ladder.ball == i and game.ladder.coins == had, "не наделось купленное: %d" % i)
		else: check(has("shop_none"), "в магазине нет кнопки")
		layout("shop")
	await tap("shelf_1")
	layout("shop")
	await reach()
	for i in Trick.NAMES.size():
		await tap("feat_%d" % i)
		layout("shop")
		var had_: bool = game.ladder.has_trick(i)
		game.ladder.coins = WeightSkins.CRAFT if i % 3 else 12
		await redraw()
		layout("shop")
		if has("buy"): await tap("buy")
		elif has("put_on"): await tap("put_on")
		check(game.ladder.has_trick(i) == (had_ or i % 3 > 0) and (not game.ladder.has_trick(i) or i in [game.ladder.trick, game.ladder.second()]), "способность купилась не так: %d" % i)
	await tap("play")
	game.ladder.coins = purse
	game.ladder.skins = own_
	game.ladder.hero = put_[0]
	game.ladder.ball = put_[1]
	# первая способность: лотерея перед первым боем за очки, кнопка боя после неё та же
	var skins_: Array = game.ladder.skins.duplicate()
	var trick_: int = game.ladder.trick
	game.ladder.skins = skins_.filter(func(q: String) -> bool: return not q.begins_with("trick"))
	game.ladder.trick = -1
	if game.ladder.owed():
		await tap("fight")
		if layout("lot"):
			await reach()
			await tap("lot_spin")
			layout("lot")
			check(game.ladder.trick >= 0 and game.ladder.has_trick(game.ladder.trick) and not game.ladder.owed(), "лотерея не отдала способность")
			for n in Trick.NAMES.size():
				menu.loot = "trick_%d" % n
				menu.lot_t = WeightMenu.SPIN * 0.999
				check(menu._lot_cell() == n, "огонёк остановился не на той: %d" % n)
				menu.lot_t = WeightMenu.SPIN + 1.0
				await redraw()
				layout("lot")
			await reach()
			check(has("fight"), "после лотереи нет кнопки боя")
			menu.open("home")
			await redraw()
	else: check(false, "лотереи нет у того, у кого нет способностей")
	game.ladder.skins = skins_ if skins_.any(func(q: String) -> bool: return q.begins_with("trick")) else game.ladder.skins
	if skins_.any(func(q: String) -> bool: return q.begins_with("trick")): game.ladder.trick = trick_
	# сундуки: вещь записана сразу, показ можно пропустить, надеть можно тут же
	var chests: int = game.ladder.chests
	game.ladder.chests = 3
	await redraw()
	layout("home")
	await tap("shop")
	for p in 3:
		await tap("shelf_%d" % p)
		layout("shop")
	for n in 3:
		var had_coins: int = game.ladder.coins
		await tap("chest")
		if not layout("chest"): return
		var what: String = menu.loot
		var art := WeightSkins.kind(what) == "trick"
		check(game.ladder.chests == 2 - n and (game.ladder.skins.has(what) if art else game.ladder.coins == had_coins + WeightSkins.number(what)), "сундук не отдал: " + what)
		menu.loot_t = 0.1
		await redraw()
		layout("chest")
		await reach()
		await tap("chest_skip")
		menu.loot_t = 3.0
		await redraw()
		layout("chest")
		await reach()
		if art and not WeightSkins.number(what) in [game.ladder.trick, game.ladder.second()]:
			await tap("chest_wear")
			layout("chest")
			check(WeightSkins.number(what) in [game.ladder.trick, game.ladder.second()], "из сундука не взялась: " + what)
		if n == 0: await tap("back")                 # копить можно: вышли и вернулись
		layout("shop" if n == 0 else "chest")
	check(not has("chest"), "сундуков нет, а кнопка есть")
	await tap("back")
	if not layout("shop"): return
	game.ladder.chests = 57
	await redraw()
	layout("shop")
	var lump: int = game.ladder.coins
	await tap("chest_all")
	menu.loot_t = 3.0
	await redraw()
	layout("chest")
	check(game.ladder.chests == 0 and menu.haul[0] == 57 and game.ladder.coins == lump + menu.haul[1], "все сундуки разом отдали не то")
	await tap("back")
	await tap("play")
	for what: String in ["coins_1", "coins_15", "coins_100"] + (WeightSkins.crafts() if book == TOP else ([] as Array[String])):      # самые длинные названия
		menu.loot = what
		menu.loot_t = 3.0
		menu.open("chest")
		await redraw()
		layout("chest")
	menu.open("home")
	await redraw()
	game.ladder.chests = chests
	# лиги
	await tap("league")
	for p in 3:
		await tap("page_%d" % p)
		if not layout("league"): return
	await reach()
	await tap("play")
	# кампания: до первого спуска, после победы, оба итога
	await tap("campaign")
	if not layout("campaign"): return
	await reach()
	var was := [game.ladder.deep, game.ladder.sunk]
	game.ladder.deep = 4
	game.ladder.sunk = 27
	await redraw()
	layout("campaign")
	menu.mode = 5
	menu.match_stats = {"kills": 12, "hits": 131, "throws": 270, "dodges": 3, "time": 1260}
	for d: Dictionary in [{"rooms": 2, "won": false, "first": false, "coins": 0, "best": true}, {"rooms": 4, "won": true, "first": true, "coins": 150, "best": true}]:
		menu.delve = d
		menu.open("result")
		await redraw()
		layout("result")
		check(has("descent") and has("campaign") and has("home"), "из итога спуска некуда идти")
	game.ladder.deep = was[0]
	game.ladder.sunk = was[1]
	menu.open("home")
	await redraw()
	# настройки
	await tap("settings")
	for tab: String in ["audio", "display", "play", "controls"]:
		await tap("settings_tab_" + tab)
		if not layout("settings"): return
		await reach()
		for a: Array in menu.areas.duplicate():
			var what: String = a[1]
			if what.begins_with("settings_tab_") or what in ["back", "fullscreen_1", "play", "exit_game", "lab", "looks", "shop", "league", "settings"]: continue
			await tap(what)
			layout("settings")
	check(menu.sfx_on and menu.sfx_level == 50 and not menu.calm, "настройки не слушаются")
	await tap("settings_tab_audio")
	menu.keyboard_action = "slide_sfx"
	await key(KEY_RIGHT)
	check(menu.sfx_level == 55, "ползунок не идёт с клавиатуры")
	for i in 11: await key(KEY_LEFT)
	check(not menu.sfx_on and menu.sfx_level == 5, "ползунок не выключает звук")
	menu.keyboard_action = ""
	await tap("settings_tab_display")
	await tap("settings_tab_controls")
	await tap("keys_1")
	layout("settings")
	await tap("play")
	if not layout("home"): return
	# бои
	await play("fight", 1)
	await play("fight", 1, 1)
	for n in [1, 2, 3, 4]:
		if n >= 2 and has("modes"): await tap("modes")
		await tap("mode_%d" % n)
		await play(menu._fight(), [1, 4, 2, 2, 0][n])
	await tap("play")
	await tap("mode_0")
	# итоги с длинными строками
	for who in 8:
		menu.mode = 1
		menu.head = ["Победа!", "2-е место", "8-е место"][who % 3]
		menu.replay_ready = who % 2 == 0
		menu.match_stats = {"kills": 7, "hits": 17, "throws": 119, "dodges": 13, "catches": 11, "tries": 14, "precise": 3, "crates": 25}
		menu.lines = ["Совет: перехватывай в последний момент, лицом к летящему ядру."]
		menu.won = game.ladder.result(1 + who % 3 * 3, [who, (who + 1) % 8, (who + 2) % 8, (who + 3) % 8], true)
		menu.open("result")
		await redraw()
		layout("result")
		if menu.won.rank_to > menu.won.rank_from:        # новая ступень: свой лист, с него обратно в итог
			for i in 20: await process_frame
			menu._rise_open()
			await redraw()
			if layout("rise"):
				await reach()
				await tap("risen")
			layout("result")
		await tap("looks")
		if layout("looks"): await tap("back")
		await tap("league")
		if layout("league"): await tap("back")
		layout("result")
		if menu.won.chest and has("chest"):              # сундук прямо из итога и обратно в итог
			await tap("chest")
			menu.loot_t = 3.0
			await redraw()
			if layout("chest"): await tap("back")
			layout("result")
	for n in 14:                          # дуэли: и победы, и поражения, и бой за щит
		menu.mode = 4
		menu.head = "Победа" if n % 4 != 3 else "Поражение"
		menu.duel_won = game.ladder.duels.result(2 if n % 4 != 3 else n % 2, 0 if n % 4 != 3 else 2)
		menu.match_stats = {"round_wins": 2, "round_losses": 1, "hits": 17, "throws": 119, "dodges": 13, "catches": 11}
		menu.open("result")
		await redraw()
		layout("result")
	for ring in [false, true]:
		menu.mode = 2
		menu.edge = ring
		menu.won = {}
		menu.match_stats = {"kills": 7, "hits": 17, "throws": 119, "dodges": 13, "catches": 11, "tries": 14, "precise": 3, "crates": 25, "saves": 4, "fell": 2}
		menu.open("result")
		await redraw()
		layout("result")
		await reach()
	await key(KEY_ESCAPE)
	layout("home")
	# мастерская не трогает прогресс
	var record: String = game.ladder.pack()
	for n in 5:
		await tap("version", 1)
		check(menu.master == (n == 4), "мастерская после %d нажатий" % (n + 1))
	if await tap("lab") and layout("lab"):
		await reach()
		for k: String in ["league", "arena", "forge", "ring", "god", "meter", "trick", "rest", "foes"]:
			await tap("lab_%s_1" % k)
			await tap("lab_%s_2" % k)
			layout("lab")
		await tap("lab_league_1")
		# «Всё открыто» действует на настоящую запись и снимается без следа
		var real: WeightLadder = game.own
		await tap("lab_full_1")
		check(real.full and real.has_trick(10) and range(8).all(func(i: int) -> bool: return real.has_hero(i) and real.has_ball(i)), "в профиле открылось не всё")
		check(not real.skins.has("hero_7") and not real.bought(7), "переключатель записал бойцов как купленных")
		var again := WeightLadder.new()
		again.keep = false
		check(again.unpack(real.pack()) and again.full and again.has_trick(5), "«всё открыто» не пережило сохранение")
		real.trick = 5
		again.unpack(real.pack())
		check(again.trick == 5, "выбранная способность не сохранилась")
		await tap("lab_full_1")
		check(not real.full and real.has_trick(5) == real.skins.has("trick_5"), "профиль не вернулся")
		check(real.trick == (5 if real.skins.has("trick_5") else -1), "снятая способность осталась выбранной")
		real.trick = int(JSON.parse_string(record).trick)
		if await tap("lab_out") and layout("home"): check(game.ladder.pack() == record, "мастерская изменила прогресс")
	layout("home")
	# выход спрашивает, Esc возвращает
	await key(KEY_ESCAPE)
	if layout("exit"):
		await reach()
		await tap("back")
	layout("home")
	menu.newer = 21
	await redraw()
	layout("home")
	check(not game.ladder.keep, "запись прогресса включена")

func _initialize() -> void:
	var only := -1
	for a in OS.get_cmdline_user_args(): if a.begins_with("--part="): only = int(a.trim_prefix("--part="))
	var n := 0
	for size: Vector2 in SIZES:
		for book: Dictionary in [{}, OLD, TOP]:
			n += 1
			if only >= 0 and n % 3 != only: continue
			await walk(size, book)
			for child in game.get_children(): if child is AudioStreamPlayer: child.stop()
			await create_timer(0.1).timeout
			game.queue_free()
			await process_frame
	for s: String in ["home", "school", "looks", "shop", "chest", "lot", "league", "rise", "settings", "pause", "result", "exit", "lab"]: if not seen.has(s): errors += 1; print("  НЕТ экран не проверен: ", s)
	print("ИТОГ меню: экранов %d, нажатий %d, надписей %d, ошибок %d" % [seen.size(), clicks, words, errors])
	quit(1 if errors else 0)
