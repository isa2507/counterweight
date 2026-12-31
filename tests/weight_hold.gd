extends SceneTree
## Каждый тик боя: ядро в руках числится ровно за одним бойцом. godot --headless -s tests/weight_hold.gd -- <с боя> <по бой>
## 0.. телефон, 500.. телефон на большом поле, 1000.. и 1500.. то же на компьютере, 2000.. дуэль на компьютере
## 3000.. и 3500.. компьютер, у каждого своя способность почти без перерыва
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var bad := 0
	var n := 0
	for m in range(int(a[0]), int(a[1])):
		var z := Weight.new({"seed": m, "arena": m % 5, "big": int(m % 1000 >= 500), "desktop": m >= 1000, "duel_mode": m >= 2000 and m < 3000, "tricks": range(8).map(func(i: int) -> int: return (m + i * 3) % 11 if m >= 3000 else -1), "trick_uses": 99, "trick_wait": 90})
		var bots := []
		var who := range(8)
		seed(m)
		who.shuffle()
		for i in z.PLAYERS:
			var b := WeightBot.new(i, hash([m, i, "inv"]), 0.8)
			var st: Dictionary = WeightLadder.RIVALS[who[i]].style
			for k: String in st: b.set(k, st[k])
			b.brave_ += 0.4
			bots.append(b)
		var log := []
		n += 1
		while not z.over:
			var inp := bots.map(func(b): return b.think(z))
			z.step(inp)
			log.append([z.tick, z.events.filter(func(e): return e.e in ["spin", "perfect", "throw", "back", "pull", "cancel", "hit", "out", "home", "land", "clash"]).map(func(e): return [e.e, e.get("p"), e.get("c"), e.get("q")])])
			if log.size() > 30: log.pop_front()
			var wrong := ""
			for c in z.cores: if c.state == Weight.HOLD and z.players[c.by].core != c.id: wrong += "ядро %d у %d, а он держит %d; " % [c.id, c.by, z.players[c.by].core]
			for p in z.players: if p.core >= 0 and (z.cores[p.core].state != Weight.HOLD or z.cores[p.core].by != p.id): wrong += "боец %d держит %d, а оно %d у %d; " % [p.id, p.core, z.cores[p.core].state, z.cores[p.core].by]
			if wrong != "":
				bad += 1
				print("м", m, " т", z.tick, " ", wrong, log.filter(func(l): return not l[1].is_empty()).slice(-7))
				break
	print("боёв ", n, " нарушений ", bad)
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit()
