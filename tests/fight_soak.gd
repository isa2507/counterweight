extends SceneTree
## Матчи ботов по новым правилам.
## godot --headless -s tests/fight_soak.gd -- <матчей> <seed> [{"правило": значение}] [уровни игрока 0: "2,1,1"] [swap]
## swap меняет углы 0-3 и 1-2: видно, даёт ли преимущество номер игрока или угол
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 20
	var s0 := int(a[1]) if a.size() > 1 else 0
	var change: Dictionary = JSON.parse_string(a[2]) if a.size() > 2 and a[2] != "" else {}
	for k in change:                                   # JSON даёт дробные числа
		if change[k] is Array: change[k] = change[k].map(func(v): return int(v))
		elif change[k] is float: change[k] = int(change[k])
	var gift: Array = Array(a[3].split(",")).map(func(v): return int(v)) if a.size() > 3 and a[3] != "" else []
	var len := []
	var r := {"n": n, "wins": [0, 0, 0, 0], "draws": 0, "len": len, "enemy": 0, "self": 0, "crumble": 0, "before": 0, "booms": 0, "push": 0, "slam": 0, "relay": 0, "air": 0, "air_kill": 0, "relay_kill": 0, "crates": 0, "pick": 0, "waste": 0, "stuck": 0}
	for m in n:
		var sim := Fight.new(s0 + m, Fight.ARENA, change)
		if a.size() > 4 and a[4] == "swap":
			for i in 2:
				var p := sim.players[i]
				var q := sim.players[3 - i]
				var t := [p.x, p.y, p.face]
				p.x = q.x; p.y = q.y; p.face = q.face
				q.x = t[0]; q.y = t[1]; q.face = t[2]
		if gift.size() == 3: sim.players[0].up = gift.duplicate()
		var bots: Array[FightBot] = []
		var last_how := ["", "", "", ""]
		for i in 4:
			if a.size() > 4 and a[4] == "beat": FightBot.beat = -1
			bots.append(FightBot.new(i, hash([s0 + m, i, "бот"]), 0.6))
		while not sim.over and sim.tick < 20000:
			var inp := []
			for b in bots:
				inp.append(b.think(sim))
			sim.step(inp)
			for e in sim.events:
				match e.e:
					"fall":
						if e.by == -1: r.crumble += 1
						elif e.by == e.p: r.self += 1
						else: r.enemy += 1
						if sim.tick < Fight.CRUMBLE_START: r.before += 1
						if e.by >= 0 and e.chain > 1: r.air_kill += 1
						if e.by >= 0 and last_how[e.p] == "relay": r.relay_kill += 1
					"boom": r.booms += 1
					"push":
						r.push += 1
						last_how[e.p] = "push"
						if e.chain > 1: r.air += 1
					"relay":
						r.relay += 1
						last_how[e.p] = "relay"
					"slam": r.slam += 1
					"break": r.crates += 1
					"pick":
						r.pick += 1
						if not e.grew: r.waste += 1
		if not sim.over: r.stuck += 1
		len.append(sim.tick / 30)
		if sim.winner < 0: r.draws += 1
		else: r.wins[sim.winner] += 1
	print("СТАТ ", JSON.stringify(r))
	quit()
