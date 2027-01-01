extends SceneTree
## от до умение : спуск целиком ботом
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for m in range(int(a[0]), int(a[1])):
		var hp := 5; var line := ""
		for n in Descent.ROOMS.size():
			if a.size() > 3 and n < int(a[3]): continue
			var s := Weight.new(Descent.rules(n, 100 * m + n).merged({"carry": hp, "tricks": [m % 12]}))
			seed(m * 10 + n)
			var b := WeightBot.new(0, m, float(a[2]))
			var ev := {}
			while not s.over and s.tick < 18000:
				var inp := [b.think(s)]
				for i in range(1, 8): inp.append(s.descent.foe(s, i))
				s.step(inp)
				for e: Dictionary in s.events:
					var k := ""
					if e.e == "hit": k = ("я" if e.p == 0 else "враг") + "%s%d" % [e.how, e.dmg]
					elif e.e in ["feint", "idle", "clank", "broke", "boss_phase", "poured"]: k = e.e + ("0" if e.get("p", 1) == 0 else "")
					if k != "": ev[k] = int(ev.get(k, 0)) + 1
			line += " | зал%d %s %dс зд%d" % [n + 1, "да" if s.winner == 0 else "нет" if s.over else "ВИСИТ", s.tick / 60, s.players[0].hp]
			if n == 3 or a.size() > 4: line += " босс%d %s" % [s.players[1].hp, ev]
			if s.winner != 0: break
			hp = mini(5, s.players[0].hp + Descent.HEAL) if n < 2 else 5
		print("R ", m, line)
	quit()
