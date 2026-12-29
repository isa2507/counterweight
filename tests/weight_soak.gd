extends SceneTree
## Матчи ботов «Противовеса»: длина, честность мест, доля краж, цена усилений.
## godot --headless -s tests/weight_soak.gd -- <матчей> <seed> [{"правило": значение}] [навыки "0.6,0.6,0.6,0.6"] [особое]
## особое: gift=ход,жар (игрок m%4 начинает с уровнями), nopick (он же не собирает усиления), nothief, nospin
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 20
	var s0 := int(a[1]) if a.size() > 1 else 0
	var change: Dictionary = JSON.parse_string(a[2]) if a.size() > 2 and a[2] != "" else {}
	for k in change:
		if change[k] is Array: change[k] = change[k].map(func(v): return int(v))
		elif change[k] is float: change[k] = int(change[k])
	var skills: Array = Array(a[3].split(",")).map(func(v): return float(v)) if a.size() > 3 and a[3] != "" else [0.6, 0.6, 0.6, 0.6]
	var odd := a[4] if a.size() > 4 else ""
	var r := {"n": n, "corner": [0, 0, 0, 0], "slot": [0, 0, 0, 0], "draws": 0, "len": [], "throws": 0, "hits": 0, "dmg2": 0, "spin": 0, "bank": 0, "stolen": 0, "steals": 0, "perfect": 0, "grab_live": 0, "hooks": 0, "slip": 0, "clash": 0, "clank": 0, "picks": 0, "miss": 0, "idle": 0, "life": 0, "far": 0, "comeback": 0, "first_out": [], "kinds": [0, 0, 0], "th": [0, 0, 0, 0], "hi": [0, 0, 0, 0]}
	for m in n:
		var sim := Weight.new(change)
		var bots: Array[WeightBot] = []
		for i in 4:
			var slot := (i + m) % 4                     # особый игрок и навыки обходят все углы
			var b := WeightBot.new(i, hash([s0 + m, slot, "ядро"]), skills[slot])
			if slot == 0:
				if odd.begins_with("gift="): sim.players[i].up = Array(odd.trim_prefix("gift=").split(",")).map(func(v): return int(v))
				if odd == "nopick": b.picks = false
				if odd == "nothief": b.thief = false
				if odd == "nospin": b.spins = false
			bots.append(b)
		var low := {}
		while not sim.over:
			var inp := []
			for b in bots: inp.append(b.think(sim))
			sim.step(inp)
			for p in sim.players:
				if p.alive:
					r.life += 1
					if p.idle > 0: r.idle += 1
					if p.idle > 180: r.far += 1
					if p.hp == 1 and sim.players.any(func(q): return q.alive and q.hp >= 3): low[p.id] = true
			for e in sim.events:
				match e.e:
					"throw":
						r.throws += 1
						r.th[(e.p + m) % 4] += 1
						if e.slip: r.slip += 1
					"hit":
						r.hits += 1
						r.hi[(e.by + m) % 4] += 1
						if e.dmg == 2: r.dmg2 += 1
						if e.spin: r.spin += 1
						if e.bank > 0: r.bank += 1
						if e.stolen: r.stolen += 1
					"steal": r.steals += 1
					"perfect": r.perfect += 1
					"grab": if e.live: r.grab_live += 1
					"hook": r.hooks += 1
					"clash": r.clash += 1
					"clank": r.clank += 1
					"miss": r.miss += 1
					"pick":
						r.picks += 1
						r.kinds[e.kind] += 1
					"out": if sim.players.filter(func(q): return q.alive).size() == 3: r.first_out.append(sim.tick / 60)
		r.len.append(sim.tick / 60)
		if sim.winner < 0: r.draws += 1
		else:
			r.corner[sim.winner] += 1
			r.slot[(sim.winner + m) % 4] += 1
			if low.has(sim.winner): r.comeback += 1
	print("СТАТ ", JSON.stringify(r))
	quit()
