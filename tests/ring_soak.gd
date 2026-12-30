extends SceneTree
## Матчи ботов по правилам «Выбей с арены»: темп, честность, цена усилений и умения.
## godot --headless -s tests/ring_soak.gd -- <матчей> <seed> [{"правило": значение}] [навыки "0.6,0.6,0.6,0.6"] [особое]
## особое: gift=ход,жар,цепь (игрок m%4 начинает с уровнями), tool=0..2 (и с оружием), taps, nodash, nosave, noparry, nopick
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
	var r := {"n": n, "len": [], "corner": [0, 0, 0, 0], "slot": [0, 0, 0, 0], "first": [], "first_out": [], "quiet": 0, "ticks": 0, "timeouts": 0, "ev": {}, "how": {}, "sunk_how": {}, "pow": [0, 0, 0, 0], "hitp": [0, 0, 0, 0], "why": {"unarmed": 0, "cd": 0, "self": 0, "free": 0}, "crack_out": [], "tool_win": [0, 0], "ups_win": [0, 0], "chest_win": [0, 0], "th": [0, 0, 0, 0], "hi": [0, 0, 0, 0], "life": [], "back": 0, "max_gap": [], "left": [0, 0, 0, 0]}
	for m in n:
		var rules := change.duplicate()
		rules["seed"] = s0 + m
		var sim := Ring.new(rules)
		var bots: Array[RingBot] = []
		for i in 4:
			var slot := (i + m) % 4
			var b := RingBot.new(i, hash([s0 + m, slot, "край"]), skills[slot])
			if slot == 0:
				if odd.begins_with("gift="): sim.players[i].up = Array(odd.trim_prefix("gift=").split(",")).map(func(v): return int(v))
				if odd == "taps": b.taps = true
				if odd == "nodash": b.dashes = false
				if odd == "nosave": b.saves = false
				if odd == "noparry": b.parries = false
				if odd == "nopick": b.picks = false
			bots.append(b)
		var last := 0
		var first := -1
		var gap := 0
		var hurt := [0, 0, 0, 0]
		var by_how := ["", "", "", ""]
		var opened := [0, 0, 0, 0]
		var tooled := [0, 0, 0, 0]
		var born := [0, 0, 0, 0]
		var behind := {}
		while not sim.over:
			var inp := []
			for b in bots: inp.append(b.think(sim))
			sim.step(inp)
			r.ticks += 1
			if odd.begins_with("tool=") :
				var p := sim.players[(4 - m % 4) % 4]
				if p.forge < 0 and sim.tick % 600 == 1:
					p.forge = int(odd.trim_prefix("tool="))
					p.charge = 3
			if last > 0 and sim.tick - last > 480: r.quiet += 1
			var top: int = sim.players.map(func(q): return q.hp).max()
			for p in sim.players: if p.hp == 1 and top == 3: behind[p.id] = true
			for e in sim.events:
				r.ev[e.e] = r.ev.get(e.e, 0) + 1
				match e.e:
					"throw":
						r.pow[e.power] += 1
						r.th[(e.p + m) % 4] += 1
					"hit":
						r.how[e.how] = r.how.get(e.how, 0) + 1
						r.hitp[e.dmg] += 1
						by_how[e.p] = e.how + str(e.dmg)
						if e.by >= 0 and e.by != e.p:
							r.hi[(e.by + m) % 4] += 1
							if first < 0: first = sim.tick
							gap = maxi(gap, sim.tick - last)
							last = sim.tick
					"open": opened[maxi(0, e.p)] += 1
					"pick": if e.kind >= 5: tooled[e.p] += 1
					"rise": born[e.p] = sim.tick
					"sunk":
						r.life.append((sim.tick - born[e.p]) / 60)
						var p := sim.players[e.p]
						r.crack_out.append(p.crack)
						if e.by < 0: r.why.self += 1
						else: r.sunk_how[by_how[e.p]] = r.sunk_how.get(by_how[e.p], 0) + 1
						var c := sim.cores[e.p]
						if e.by >= 0: r.why["cd" if p.pull_cd > 0 else ("free" if sim.anchor(c) else "unarmed")] += 1
						if r.first_out.size() < m + 1: r.first_out.append(sim.tick / 60)
		r.len.append(sim.tick / 60)
		r.first.append(first / 60.0)
		r.max_gap.append(gap / 60)
		if sim.tick >= sim.rules.limit * 60: r.timeouts += 1
		if sim.winner >= 0:
			r.corner[sim.winner] += 1
			r.slot[(sim.winner + m) % 4] += 1
			r.left[sim.players[sim.winner].hp] += 1
			if behind.has(sim.winner): r.back += 1
			var ups: Array = sim.players.map(func(q): return q.up[0] + q.up[1] + q.up[2])
			if ups.max() > ups.min():
				r.ups_win[1] += 1
				if ups[sim.winner] == ups.max(): r.ups_win[0] += 1 
			if tooled.max() > 0:
				r.tool_win[1] += 1
				if tooled[sim.winner] == tooled.max(): r.tool_win[0] += 1
	print("СТАТ ", JSON.stringify(r))
	quit()
