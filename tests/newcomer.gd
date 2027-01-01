extends SceneTree
## Путь новичка на компьютере: первый урок обязателен, за очки пускают после первого зала, старые игроки ничего не теряют.
var bad := 0
func ok(yes: bool, what: String, more: Variant = "") -> void:
	print("да  " if yes else "НЕТ ", what, "" if yes else "  <- %s" % [more])
	if not yes: bad += 1

func fresh() -> WeightLadder:
	var l := WeightLadder.new()
	l.keep = false
	return l

func _initialize() -> void:
	WeightView.PC = true
	var g: Node = load("res://weight/main.tscn").instantiate()
	root.add_child(g)
	for i in 3: await process_frame
	var l := fresh()
	g.ladder = l
	g.hud.menu.ladder = l
	var menu: WeightMenu = g.hud.menu
	ok(l.raw() and not l.ranked(), "новый человек: урока не было, рейтинг закрыт")
	for what: String in ["fight", "duel", "descent", "play_free", "play_edge"]:
		g.start(-1)
		menu.open("home")
		menu._tap(what)
		for i in 3: await physics_frame
		ok(g.mode == 0 and g.brief, "«%s» ведёт в первый урок" % what, [g.mode, g.brief])
	g.wait = 0
	var seen := [g.lesson]
	for n in 5:                                       # каждый шаг засчитан по своему счётчику
		var p: Weight.Player = g.sim.players[0]
		match int(g.lesson):
			0: p.throws = 1
			2:
				p.top = 2
				p.irons = 1
			5: p.hits += 1
			6: p.guards += 1
			7: p.dodges += 1
		for i in 3: await physics_frame
		seen.append(g.lesson)
	ok(seen.slice(0, 5) == [0, 2, 5, 6, 7] and g.lesson > g.PC_LAST, "в уроке пять шагов", seen)
	ok(l.drill, "урок записан")
	for i in 140: await physics_frame
	ok(menu.visible and menu.screen == "campaign", "после урока открыта кампания", menu.screen)
	menu._tap("fight")
	ok(menu.screen == "campaign" and not l.ranked(), "без первого зала бой за очки ведёт в кампанию")
	l.delve(0)
	ok(not l.ranked(), "погиб в первом зале: ещё закрыто")
	l.delve(1)
	ok(l.ranked(), "первый зал пройден: рейтинг открыт")
	l.skins.append(WeightSkins.id("trick", 0))
	menu._tap("fight")
	for i in 3: await physics_frame
	ok(g.mode == 1, "и бой за очки начинается", [g.mode, menu.screen])
	ok(g.hud.keys, "в первых боях кнопки внизу есть")
	l.fights = 3
	g.start(1)
	ok(not g.hud.keys and g.view.body == g.hud.desk, "с четвёртого боя кнопок нет, всё у бойца")
	menu.panel = true
	g.start(1)
	ok(g.hud.keys and not g.view.body, "настройка возвращает кнопки")
	var old := fresh()
	old.fights = 5
	ok(not old.raw() and old.ranked(), "кто уже играл, ничего не теряет")
	print("ИТОГ нарушений ", bad)
	quit(1 if bad else 0)
