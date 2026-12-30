extends SceneTree
# что даёт сшибка: кому достаётся раскалённое ядро, какой силы и чем кончается следующий бросок
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var sk := float(a[1])
	var rules: Dictionary = JSON.parse_string(a[2]) if a.size() > 2 else {}
	var t0 := Time.get_ticks_msec()
	var r := {"боёв": 0, "сшибок": 0, "раскалено": 0, "сила3_даром": 0, "бросков_раск": 0, "урон_раск": 0, "урон_всего": 0, "убил_раск": 0, "убито": 0, "далеко": 0, "дистанция": [0, 0, 0, 0, 0, 0, 0, 0]}
	for m in range(int(a[0]), int(a[0]) + 200):
		if Time.get_ticks_msec() - t0 > 50000: break
		var ru := {"seed": m, "arena": m % 5}
		ru.merge(rules)
		var z := Weight.new(ru)
		var bots := []
		for i in 4: bots.append(WeightBot.new(i, m * 10 + i, sk))
		var glow := [false, false, false, false]      # летящее ядро брошено раскалённым после сшибки
		var ready := [0, 0, 0, 0]
		while not z.over:
			var inp := []
			for b in bots: inp.append(b.think(z))
			for i in 4: ready[i] = z.cores[i].warm if ready[i] > 0 else 0
			var held := z.cores.map(func(c): return c.warm > 0)
			z.step(inp)
			for e in z.events:
				if e.e == "clash":
					r["сшибок"] += 1
					for q in [e.p, e.q]:
						ready[q] = z.cores[q].warm
						if ready[q] > 0:
							r["раскалено"] += 1
							r["сила3_даром"] += int(z.cores[q].warm_lv == 3)
						var d := Vector2(z.players[q].x - e.x, z.players[q].y - e.y).length() / 10000.0
						r["дистанция"][mini(7, int(d))] += 1
				elif e.e == "spin":
					glow[e.p] = ready[e.p] > 0
					ready[e.p] = 0
				elif e.e == "throw": r["бросков_раск"] += int(glow[e.p])
				elif e.e == "hit" and e.by >= 0 and e.by != e.p:
					r["урон_всего"] += e.dmg
					if glow[e.by]: r["урон_раск"] += e.dmg
				elif e.e in ["out", "kill"]:
					r["убито"] += 1
					if e.get("by", -1) >= 0 and glow[e.by]: r["убил_раск"] += 1
		r["боёв"] += 1
	print("СШ ", JSON.stringify(r))
	quit()
