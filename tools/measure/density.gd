extends SceneTree
## dens.gd от до : что видит игрок (место 0, умение 0.9 или 0.35 против 0.6): есть ли враг на экране, рядом, сколько бьют
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for m in range(int(a[0]), int(a[1])):
		seed(m)
		var k0: float = [0.9, 0.35][m % 2]
		var s := Weight.new({"desktop": true, "big": 2, "seed": 9000 + m, "arena": m % 5, "map": m / 5 % 3, "spawn_shift": Weight.spawn_shift(9000 + m)})
		var kit := range(22); kit.shuffle()
		var b: Array[WeightBot] = []
		for p in s.players:
			p.trick = kit[p.id]; p.uses = 3
			var q := WeightBot.new(p.id, hash([m, p.id]), k0 if p.id == 0 else 0.6); q._mood(); b.append(q)
		var live := [0, 0, 0, 0, 0]; var see := [0, 0, 0, 0, 0]; var near_ := [0, 0, 0, 0, 0]; var hits := [0, 0, 0, 0, 0]; var gone := 0; var longest := 0; var by := 0; var took := 0
		while not s.over and s.tick < 24000:
			s.step(b.map(func(q: WeightBot) -> Array: return q.think(s)))
			var w := mini(4, s.tick / 3600)
			for e: Dictionary in s.events: if e.e == "hit":
				hits[w] += 1
				by += int(e.get("by", -1) == 0)
				took += int(e.p == 0)
			for p in s.players:
				if not p.alive: continue
				live[w] += 1
				var v := false; var n := false
				for q in s.players:
					if q.id == p.id or not q.alive: continue
					if absi(q.x - p.x) < 85000 and absi(q.y - p.y) < 48000: v = true
					if absi(q.x - p.x) < 50000 and absi(q.y - p.y) < 40000: n = true
				see[w] += int(v); near_[w] += int(n)
				if p.id == 0:
					gone = 0 if v else gone + 1
					longest = maxi(longest, gone)
		print("M ", JSON.stringify({"k": k0, "place": s.players[0].place, "t": s.tick / 60, "live": live, "see": see, "near": near_, "hits": hits, "empty": longest / 60, "by": by, "took": took}))
	quit()
