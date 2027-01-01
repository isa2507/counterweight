extends SceneTree
## skill от до [hi=0.9 lo=0.35] [правило=число ...] : сильные (n=4, сколько их) против слабых на большом поле: места, кто кого и чем, кого добили третьим
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var hi := 0.9; var lo := 0.35; var n := 4
	for x in a.slice(2):
		if x.begins_with("hi="): hi = float(x.trim_prefix("hi="))
		if x.begins_with("lo="): lo = float(x.trim_prefix("lo="))
		if x.begins_with("n="): n = int(x.trim_prefix("n="))
	for m in range(int(a[0]), int(a[1])):
		seed(m)
		var r := {"desktop": true, "big": 2, "seed": 9000 + m, "arena": m % 5, "map": m / 5 % 3, "spawn_shift": Weight.spawn_shift(9000 + m)}
		for x in a.slice(2): if "=" in x and not x.left(3) in ["hi=", "lo="] and not x.begins_with("n="): r[x.get_slice("=", 0)] = str_to_var(x.get_slice("=", 1))
		var s := Weight.new(r)
		var kit := range(22); kit.shuffle()
		var who := [0, 1, 2, 3, 4, 5, 6, 7]; who.shuffle()
		var good := {}
		for i: int in who.slice(0, n): good[i] = true
		var b: Array[WeightBot] = []
		for p in s.players:
			p.trick = kit[p.id]; p.uses = 3
			var q := WeightBot.new(p.id, hash([m, p.id]), hi if good.has(p.id) else lo); q._mood(); b.append(q)
		var last := {}                       # кто и когда бил
		var busy := {}
		while not s.over and s.tick < 24000:
			var was := s.players.map(func(p: Weight.Player) -> Array: return [p.hp, p.tied, p.open, p.tired, p.grab, p.bare])
			s.step(b.map(func(q: WeightBot) -> Array: return q.think(s)))
			for e: Dictionary in s.events:
				if e.e != "hit": continue
				var by: int = e.get("by", -1)
				var p: Weight.Player = s.players[e.p]
				var near_ := 0
				for q in s.players: near_ += int(q.id != p.id and q.alive and s.near(p, q.x, q.y, 50000))
				var others: Dictionary = last.get(e.p, {})
				var third := by >= 0 and others.keys().any(func(k: int) -> bool: return k != by and s.tick - int(others[k]) < 360)
				print("H ", JSON.stringify({"m": m, "min": s.tick / 3600, "me": int(good.has(e.p)), "by": -1 if by < 0 else int(good.has(by)), "self": int(by == e.p), "how": e.how, "pw": e.power, "dmg": was[e.p][0] - p.hp, "hp": was[e.p][0], "dead": int(e.kill), "near": near_, "third": int(third), "open": int(was[e.p][2] > 0), "tied": int(was[e.p][1] > 0), "grab": int(was[e.p][4] > 0), "bare": int(was[e.p][5] > 0)}))
				others[by] = s.tick
				last[e.p] = others
		print("M ", JSON.stringify({"m": m, "t": s.tick / 60, "good": s.players.filter(func(p: Weight.Player) -> bool: return good.has(p.id)).map(func(p: Weight.Player) -> int: return p.place), "bad": s.players.filter(func(p: Weight.Player) -> bool: return not good.has(p.id)).map(func(p: Weight.Player) -> int: return p.place)}))
	quit()
