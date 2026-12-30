extends SceneTree
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var hist := {}
	var dist := []
	var ft := []
	var plan := {}
	var res := {}
	for m in 5:
		var sim := Ring.new({"seed": int(a[0]) + m})
		var bots: Array[RingBot] = []
		for i in 4: bots.append(RingBot.new(i, hash([int(a[0]) + m, i]), 0.6))
		var born := [0, 0, 0, 0]
		var near := [0, 0, 0, 0]
		while not sim.over:
			var inp := []
			for b in bots: inp.append(b.think(sim))
			var pl := bots.map(func(b): return b.plans.duplicate())
			sim.step(inp)
			for e in sim.events:
				if e.e == "throw":
					born[e.p] = sim.tick
					var best := 1e9
					for q in sim.players:
						if q.id != e.p and q.alive: best = minf(best, Vector2(q.x - e.x, q.y - e.y).length())
					dist.append(best / 10000.0)
				if e.e == "hit" and e.how in ["fly", "back"]:
					ft.append(sim.tick - born[e.by])
					var k: String = pl[e.p].get(e.by, "нет")
					res[e.how + " " + k] = res.get(e.how + " " + k, 0) + 1
	dist.sort(); ft.sort()
	print("дистанция броска ", [0.1, 0.25, 0.5, 0.75, 0.9].map(func(k): return snappedf(dist[int(dist.size() * k)], 0.1)), " полёт до попадания ", [0.1, 0.25, 0.5, 0.75, 0.9].map(func(k): return ft[int(ft.size() * k)]), " что решил попавшийся ", res)
	quit()
