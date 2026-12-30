extends SceneTree
## Бои ботов на большом поле: темп, теснота, честность мест, нагрузка. Складывает tests/large.py.
## godot --headless -s tests/large_soak.gd -- <боёв> <seed> '{"правило": значение}' [навык]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var change: Dictionary = JSON.parse_string(a[2])
	for k: String in change:
		if change[k] is Array: change[k] = change[k].map(func(v: Variant) -> int: return int(v))
		elif change[k] is float: change[k] = int(change[k])
	for m in int(a[0]):
		var rules := {"big": 1, "arena": (int(a[1]) + m) % 5}
		rules.merge(change, true)
		rules["seed"] = int(a[1]) + m
		var sim := Weight.new(rules)
		var bots: Array[WeightBot] = []
		for i in sim.PLAYERS: bots.append(WeightBot.new(i, hash([rules.seed, i, "ядро"]), float(a[3]) if a.size() > 3 else 0.6))
		var r := {"hits": 0, "first": 0, "out1": 0, "near": 0, "crowd": 0, "life": 0, "near_max": 0, "clash": 0, "dash": 0, "us": 0, "peak": 0, "quiet": 0, "outs": 0, "forge": 0, "fall": 0, "burst": 0, "pick": 0, "open": 0, "duel": 0, "slow": 0, "arena": int(rules.arena)}
		var last := 0
		while not sim.over:
			var t0 := Time.get_ticks_usec()
			var inp := []
			for b in bots: inp.append(b.think(sim))
			sim.step(inp)
			var t := Time.get_ticks_usec() - t0
			r.us += t
			r.peak = maxi(r.peak, t)
			if t > 3000: r.slow += 1
			for e: Dictionary in sim.events:
				if e.e == "hit":
					r.hits += 1
					if r.first == 0: r.first = sim.tick
					r.quiet = maxi(r.quiet, sim.tick - last)
					last = sim.tick
				elif e.e == "out":
					r.outs += 1
					if r.out1 == 0: r.out1 = sim.tick
				elif e.e in ["clash", "dash", "forge", "burst", "pick", "open"]: r[e.e] += 1
				elif e.e == "duel": r.duel = sim.tick
				if e.e == "hit" and e.how == "fall": r.fall += 1
			for p in sim.players:
				if not p.alive or sim.tick % 4 > 0: continue
				r.life += 1
				var near := 0
				for c in sim.cores: if c.hits() and c.by != p.id and sim.near(p, c.x, c.y, 50000): near += 1
				for q in sim.players: if q.id != p.id and q.alive and sim.near(p, q.x, q.y, 50000): r.crowd += 1
				if near > 0: r.near += 1
				if near > 1: r.near_max += 1
		r["len"] = sim.tick
		r["win"] = sim.winner
		print("Д ", JSON.stringify(r))
	quit()
