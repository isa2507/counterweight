extends SceneTree
## от до : победы стороны me: только сильный, только смертельный, только лёгкий - против всех ударов; умение 0.9 против 0.5
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var r := {}; var ev := {}
	for m in range(int(a[0]), int(a[1])):
		for k in ["light", "strong", "deadly", "skill"]:
			var me := m % 2
			var s := Weight.new({"desktop": true, "duel_mode": true, "seed": 12000 + m, "arena": m % 5, "map": m / 5 % 3})
			var b: Array[WeightBot] = []
			seed(m)
			for p in s.players:
				var q := WeightBot.new(p.id, hash([m, p.id]), (0.9 if p.id == me else 0.5) if k == "skill" else 0.7)
				if p.id == me and k != "skill": q.load_ = {"light": [1.0, 0.0, 0.0], "strong": [0.0, 1.0, 0.0], "deadly": [0.0, 0.0, 1.0]}[k]
				q._mood(); b.append(q)
			while not s.over and s.tick < 10800:
				s.step(b.map(func(q: WeightBot) -> Array: return q.think(s)))
				if k == "skill":
					for e: Dictionary in s.events:
						if e.e in ["feint", "idle", "hit"]:
							var n: String = e.e + ("%d%s-%d" % [e.power, e.how, e.dmg] if e.e == "hit" else "")
							ev[n] = int(ev.get(n, 0)) + 1
			var x: Array = r.get_or_add(k, [0, 0, 0]); x[0] += 1; x[1] += int(s.winner == me); x[2] += s.tick / 60
	print("M ", JSON.stringify(r)); print("E ", JSON.stringify(ev))
	quit()
