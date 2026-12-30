extends SceneTree
## Матчи ботов «Противовеса»: длина, честность мест, чем бьют, цена усилений.
## godot --headless -s tests/weight_bench.gd -- <матчей> <seed> [{"правило": значение}] [навыки "0.6,0.6,0.6,0.6"] [особое]
## особое: gift=ход,жар,цепь (игрок m%4 начинает с уровнями), nopick (он не собирает усиления), nograb (не отбирает), taps (бьёт только тапом), nopull (не подтягивается)
func meet(z: Weight) -> bool:                      # открылась ли пешая дорога хоть между двумя бойцами
	for a in z.players:
		var i0 := Weight.cell(a.x, a.y)
		var seen := {i0: true}
		var q := [i0]
		while not q.is_empty():
			var i: int = q.pop_back()
			for b in z.players: if b.id != a.id and b.alive and Weight.cell(b.x, b.y) == i: return true
			for d in Weight.DIRS:
				var v := Vector2i(i % 15, i / 15) + d
				if z.at(v.x, v.y) == Weight.FREE and not seen.has(v.y * 15 + v.x):
					seen[v.y * 15 + v.x] = true
					q.append(v.y * 15 + v.x)
	return false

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
	var r := {"n": n, "corner": [0, 0, 0, 0], "slot": [0, 0, 0, 0], "map": [0, 0, 0], "draws": 0, "len": [], "first_out": [], "second_out": [], "first_hit": [], "meet": [], "irons": 0, "pulls": 0, "up": [0, 0, 0], "sh": 0, "fix": 0, "how": {}, "kill": {}, "dmg": [0, 0, 0, 0], "ev": {}, "th": [0, 0, 0, 0], "hi": [0, 0, 0, 0], "left": [0, 0, 0, 0], "power": [0, 0, 0, 0], "lnt": [0, 0, 0, 0], "quiet": 0, "calm": [], "self": 0, "comeback": 0, "loose": 0, "busy": [0, 0, 0, 0, 0, 0], "loud": 0, "ticks": 0, "fly_t": [], "pow": [0, 0, 0, 0], "why": {}, "life": 0, "still": 0}
	r["matches"] = []
	for m in n:
		var rules := change.duplicate()
		rules["seed"] = s0 + m
		var sim := Weight.new(rules)
		var bots: Array[WeightBot] = []
		for i in 4:
			var slot := (i + m) % 4                     # особый игрок и навыки обходят все углы
			var b := WeightBot.new(i, hash([s0 + m, slot, "ядро"]), skills[slot])
			if slot == 0:
				if odd.begins_with("gift="): sim.players[i].up = Array(odd.trim_prefix("gift=").split(",")).map(func(v): return int(v))
				sim.players[i].forge = sim.players[i].up.find(3)
				if odd == "nopick": b.picks = false
				if odd == "nograb": b.grabs = false
				if odd == "taps": b.taps = true
				if odd == "nopull": b.pulls = false
			bots.append(b)
		var low := {}
		var met := false
		var born := {}
		var hit := false
		var last := 0
		var gap := 0
		var prev_hit := -999
		var row := {"seed": s0 + m, "map": sim.map, "enemy": -1, "whiffs": 0, "paid": 0, "backs": 0, "users": [], "throws": 0, "duel": -1, "bursts": 0, "hits": 0, "clashes": 0}
		while not sim.over:
			var inp := []
			for b in bots: inp.append(b.think(sim))
			sim.step(inp)
			if sim.tick % 1200 == 0 and sim.tick <= 4800:       # сколько ящиков и усилений на 20, 40, 60, 80 с
				var q := sim.tick / 1200 - 1
				r.lnt[q] += 1
				for i in sim.cells: if i == Weight.CRATE or i == Weight.IRON: r.left[q] += 1
				for p in sim.players: r.power[q] += p.up[0] + p.up[1] + p.up[2]
			for p in sim.players:
				if p.alive:
					r.life += 1
					if sim.cores[p.id].by != p.id or not sim.cores[p.id].state in [Weight.HOME, Weight.HOLD]: r.loose += 1
					if p.vx == 0 and p.vy == 0: r.still += 1
					if p.hp == 1 and sim.players.any(func(q): return q.alive and q.hp >= 2): low[p.id] = true
			if not met and sim.tick % 20 == 0 and meet(sim):
				met = true
				r.meet.append(sim.tick / 60)
			r.ticks += 1                                      # сколько опасного в кадре и сколько громких событий
			r.busy[mini(5, sim.cores.filter(func(c): return c.hits()).size() + sim.lit.size() + int(sim.grates.keys().any(func(g): return sim.vent(g).x > 1 and sim.cells[g] == Weight.FREE)))] += 1
			for e in sim.events:
				if e.e == "whiff": row.whiffs += 1
				if e.e == "throw": row.throws += 1
				if e.e == "burst": row.bursts += 1
				if e.e == "clash": row.clashes += 1
				if e.e == "duel": row.duel = sim.tick
				if e.e == "hit":
					row.hits += 1
					if e.by >= 0 and e.by != e.p and row.enemy < 0: row.enemy = sim.tick
					if e.pay: row.paid += 1
					if e.how == "back":
						row.backs += 1
						if not row.users.has(e.by): row.users.append(e.by)
				r.ev[e.e] = r.ev.get(e.e, 0) + 1
				if e.e in ["break", "throw", "back", "blast", "lit", "clash", "hit", "block", "perfect", "pick", "out", "bounce", "land", "miss", "dropped"]: r.loud += 1
				if e.e == "break" and prev_hit >= sim.tick - 60 and sim.players.any(func(q): return (q.kx != 0 or q.ky != 0) and absi(q.x - e.x) + absi(q.y - e.y) < 16000): r.ev["ram"] = r.ev.get("ram", 0) + 1
				if e.e == "hit": prev_hit = sim.tick
				if e.e == "hit" and e.pay: r.ev["paid"] = r.ev.get("paid", 0) + 1      # расплата: ударили, пока цепь держала
				if e.e == "bounce" and e.post >= 0: r.ev["post"] = r.ev.get("post", 0) + 1
				if e.e == "hit" and e.how == "fly" and e.by >= 0 and sim.cores.any(func(k): return k.posts > 0 and k.state == Weight.LIE and k.t >= sim.rules.lie - 1 and absi(k.x - e.x) + absi(k.y - e.y) < 200): r.ev["post_hit"] = r.ev.get("post_hit", 0) + 1
				if e.e == "miss": r.why[e.why] = r.why.get(e.why, 0) + 1
				if e.e == "throw":
					born[e.p] = sim.tick
					r.pow[e.power] += 1
				if e.e == "hit" and e.how == "fly": r.fly_t.append(sim.tick - born.get(e.by, 0))
				match e.e:
					"throw": r.th[(e.p + m) % 4] += 1
					"pick":
						if e.kind == Weight.SHIELD: r.sh += 1
						elif e.kind == Weight.PLATE: r.fix += 1
						else: r.up[e.kind] += 1
					"hit":
						r.how[e.how] = r.how.get(e.how, 0) + 1
						r.dmg[mini(e.dmg, 3)] += 1
						if e.by == e.p: r.self += 1
						elif e.by >= 0: r.hi[(e.by + m) % 4] += 1
						if e.kill: r.kill[e.how] = r.kill.get(e.how, 0) + 1
						if not hit:
							hit = true
							r.first_hit.append(sim.tick / 60)
						r.quiet = maxi(r.quiet, sim.tick - last)
						if last > 0: gap = maxi(gap, sim.tick - last)
						last = sim.tick
					"out":
						var k := sim.players.filter(func(q): return q.alive).size()
						if k == 3: r.first_out.append(sim.tick / 60)
						if k == 2: r.second_out.append(sim.tick / 60)
		row["ticks"] = sim.tick
		row["timeout"] = sim.tick >= sim.rules.limit * Weight.TPS and sim.players.filter(func(q): return q.alive).size() > 1
		row["winner"] = sim.winner
		r.matches.append(row)
		r.len.append(sim.tick / 60)
		r.calm.append(maxi(gap, sim.tick - last) / 60)
		r.map[sim.map] += 1
		if sim.winner < 0: r.draws += 1
		else:
			r.corner[sim.winner] += 1
			r.slot[(sim.winner + m) % 4] += 1
			if low.has(sim.winner): r.comeback += 1
	print("СТАТ ", JSON.stringify(r))
	quit()
