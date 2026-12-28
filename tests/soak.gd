extends SceneTree
## Матчи ботов: длина, причины выбывания, честность стартов.
## godot --headless -s tests/soak.gd -- <матчей> <начальный seed>
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 20
	var s0 := int(a[1]) if a.size() > 1 else 0
	var len := []
	var wins := [0, 0, 0, 0]
	var draws := 0
	var r := {"enemy": 0, "self": 0, "crumble": 0, "fight_before": 0, "booms": 0, "push": 0, "slam": 0}
	for m in n:
		var sim := Sim.new()
		var bots: Array[Bot] = []
		for i in 4:
			bots.append(Bot.new(i, (s0 + m) * 10 + i + 1, 0.6))
		while not sim.over and sim.tick < 20000:
			var inp := []
			for b in bots:
				inp.append(b.think(sim))
			sim.step(inp)
			for e in sim.events:
				if e.e == "fall":
					var by: int = e.by
					if by == -1: r.crumble += 1
					elif by == e.p: r.self += 1
					else: r.enemy += 1
					if sim.tick < Sim.CRUMBLE_START: r.fight_before += 1
				elif e.e == "boom": r.booms += 1
				elif e.e == "push": r.push += 1
				elif e.e == "slam": r.slam += 1
		if not sim.over: print("ЗАВИС seed ", s0 + m)
		len.append(sim.tick / 30)
		if sim.winner < 0: draws += 1
		else: wins[sim.winner] += 1
	len.sort()
	print(JSON.stringify({"n": n, "len_min": len[0], "len_med": len[n / 2], "len_max": len[-1], "wins": wins, "draws": draws, "r": r}))
	quit()
