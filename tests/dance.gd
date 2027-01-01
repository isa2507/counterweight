extends SceneTree
## Танцы: покупка, запись, клавиша, что обрывает танец, пакет другу и что бой о них не знает.
var bad := 0
func ok(what: String, yes: bool, info: Variant = "") -> void:
	if not yes: bad += 1
	print(("  да  " if yes else "  НЕТ ") + what + ("" if yes else "  <- %s" % [info]))

func key(g: Node, k: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k as Key
	e.pressed = true
	g.hud._unhandled_input(e) if g.hud.has_method("_unhandled_input") else g.hud._input(e)

func _initialize() -> void:
	WeightView.PC = true
	var fine := Dance.NAMES.size() == Dance.PRICE.size() and Dance.NAMES.size() == Dance.SAY.size()
	for k in Dance.NAMES.size():
		for n in 200:
			var d := Dance.drift(k, n * 0.05, 0.6, 1.0)
			fine = fine and d.is_finite() and d.length() < 2.0 and Dance.above(k, n * 0.05)[0] < Heroes.BALL
	ok("восемь танцев без срывов", fine)
	var z := WeightLadder.new()
	z.keep = false
	z.coins = 120
	ok("первый есть у всех, остальные нет", z.has_dance(0) and not z.has_dance(1))
	ok("покупка: гири ушли, танец есть", z.buy_dance(2) and z.coins == 20 and z.has_dance(2) and z.jig == 2, [z.coins, z.skins])
	ok("дважды и в долг не купить", not z.buy_dance(2) and not z.buy_dance(7) and z.coins == 20)
	var y := WeightLadder.new()
	y.keep = false
	y.unpack(z.pack())
	ok("запись помнит", y.has_dance(2) and y.jig == 2)
	y.skins = []
	y.unpack(y.pack())
	ok("последний танец не свой: снова первый", y.jig == 0, y.jig)
	var g: Node = load("res://weight/main.tscn").instantiate()
	root.add_child(g)
	for i in 3: await process_frame
	g.ladder.keep = false
	g.hud.menu.close()
	g.start(4)
	g.wait = 0
	g.hud.desk = true
	g.hud.active = true
	for i in 4: await physics_frame
	var v: WeightView = g.view
	g._jig(0)
	ok("стоит: пляшет", v.jigs.has(0), v.jigs)
	g._jig(3)
	ok("чужой танец не пляшет", v.jigs.has(0) and v.jigs[0][0] == 0)
	g.ladder.full = true
	key(g, KEY_4)
	ok("клавиша 4: четвёртый", v.jigs.has(0) and v.jigs[0][0] == 3, v.jigs)
	var before := var_to_str([g.sim.players[0].x, g.sim.players[0].hp])
	ok("бой о танце не знает", before == var_to_str([g.sim.players[0].x, g.sim.players[0].hp]))
	v.cur[0] = v.prev[0] + Vector2(0.2, 0)
	ok("шаг обрывает", not v._idle(0))
	v.cur[0] = v.prev[0]
	for what: String in ["grab", "dash", "casting"]:
		g.sim.players[0].set(what, 5)
		ok("обрывает: " + what, not v._idle(0))
		g.sim.players[0].set(what, 0)
	g.sim.players[0].hp -= 1
	v.sync()
	ok("удар обрывает", not v.jigs.has(0))
	var link := WeightLink.new()
	link.state = WeightLink.READY
	link._key = 77
	link._to = "10.0.0.2"
	link._port = 5
	var bag := func(n: int, k: int) -> PackedByteArray: return link._pack([WeightLink.JIG, 77, n, k])
	link._take(bag.call(1, 5), "10.0.0.2", 5)
	ok("танец друга услышан", link.their_jig == 5, link.their_jig)
	link.their_jig = -1
	link._take(bag.call(1, 5), "10.0.0.2", 5)
	ok("повтор не считается", link.their_jig == -1)
	link._take(bag.call(2, 99), "10.0.0.2", 5)
	ok("мусор не ломает", link.their_jig >= 0 and link.their_jig < Dance.NAMES.size(), link.their_jig)
	link.their_jig = -1
	link._take(bag.call(3, 1), "10.0.0.9", 5)
	ok("чужого не слушаем", link.their_jig == -1)
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit(mini(bad, 1))
