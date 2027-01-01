extends SceneTree
## вид от до : ffa35 | ffa60 | top | duel
func _bot(id: int, m: int, k: float) -> WeightBot:
	var b := WeightBot.new(id, hash([m, id]), k); b._mood(); return b
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for m in range(int(a[1]), int(a[2])):
		seed(m)
		if a[0] == "duel":
			for load_ in [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0], "skill"]:
				var me := m % 2
				var s := Weight.new({"desktop": true, "duel_mode": true, "seed": 7000 + m, "arena": m % 5, "map": m / 5 % 3})
				var b: Array[WeightBot] = []
				for p in s.players: b.append(_bot(p.id, m, 0.6))
				if load_ is String: b[me].skill = 0.9; b[1 - me].skill = 0.4
				else: b[me].load_ = load_; b[me]._mood()
				while not s.over and s.tick < 10800: s.step(b.map(func(q: WeightBot) -> Array: return q.think(s)))
				print("D ", JSON.stringify({"k": str(load_), "w": int(s.winner == me), "t": s.tick / 60}))
			continue
		var s := Weight.new({"desktop": true, "big": 2, "seed": 5000 + m, "arena": m % 5, "map": m / 5 % 3, "spawn_shift": Weight.spawn_shift(5000 + m)})
		var b: Array[WeightBot] = []
		var kit := range(22); kit.shuffle()
		for p in s.players:
			var k := 0.35 if a[0] == "ffa35" else 0.6
			if a[0] == "top": k = 0.9 if p.id == m % 8 else 0.45
			if a[0] != "ffa35": p.trick = kit[p.id]; p.uses = 3
			b.append(_bot(p.id, m, k))
		var first := [-1, -1, -1, -1, -1, -1, -1, -1]; var dead := first.duplicate(); var how := {}; var lastp := first.duplicate(); var hits := 0
		var quiet := [0, 0, 0, 0, 0, 0, 0, 0]; var seen := [0, 0, 0, 0, 0, 0, 0, 0]
		while not s.over:
			s.step(b.map(func(q: WeightBot) -> Array: return q.think(s)))
			for e: Dictionary in s.events:
				if e.e == "hit":
					hits += 1; lastp[e.p] = str(e.how) + str(e.power)
					for i: int in [e.p, e.get("by", -1)]:
						if i < 0: continue
						if first[i] < 0: first[i] = s.tick / 60
						quiet[i] = maxi(quiet[i], s.tick - seen[i]); seen[i] = s.tick
			for p in s.players:
				if not p.alive and dead[p.id] < 0: dead[p.id] = s.tick / 60; how[lastp[p.id]] = int(how.get(lastp[p.id], 0)) + 1
		print("B ", JSON.stringify({"k": a[0], "t": s.tick / 60, "w": s.winner, "top": int(s.winner == m % 8), "place": s.players[m % 8].place, "first": first, "dead": dead, "how": how, "hits": hits, "quiet": quiet.map(func(q): return q / 60), "kit": s.players.map(func(p): return p.trick)}))
	quit()
