extends SceneTree
## Дуэль по сети: встреча, потери пакетов, одинаковый бой у обоих, чужой мусор, разные версии, обрыв.
## godot --headless --fixed-fps 60 -s tests/lan.gd -- --fake={} --feed=
var bad := 0
func ok(what: String, yes: bool, info: Variant = "") -> void:
	if not yes: bad += 1
	print(("  да  " if yes else "  НЕТ ") + what + ("" if yes else "  <- %s" % [info]))

class Leaky extends WeightLink:       # теряет пакеты и задерживает их вразнобой, как плохой Wi-Fi
	var drop := 0.33
	var slow := Vector2i.ZERO         # мс дороги: от и до
	var spike := 0                    # мс: раз в секунду связь замирает
	var _road := []
	func _send(b: PackedByteArray, to := _to, port := _port) -> void:
		if randf() < drop: return
		if slow == Vector2i.ZERO: super(b, to, port)
		else:
			var now := Time.get_ticks_msec()
			var at := now + randi_range(slow.x, slow.y)
			if spike > 0 and now % 1000 < spike: at = maxi(at, now - now % 1000 + spike)
			_road.append([at, b, to, port])
	func poll() -> void:
		var now := Time.get_ticks_msec()
		for r: Array in _road.filter(func(x: Array) -> bool: return x[0] <= now): super._send(r[1], r[2], r[3])
		_road = _road.filter(func(x: Array) -> bool: return x[0] > now)
		super()

## Бой двух ботов в настоящем времени, у каждого свои часы. Возвращает, что вышло.
func duel(a: Leaky, b: Leaky, secs: float, offset := 0) -> Dictionary:
	var links := [a, b]
	var aheads := []
	var wits := []
	var stood := [0, 0]
	var run_ := [0, 0]
	var worst := 0
	var cost := 0
	var outs := [0, 0]
	var gap := 0.0
	for i in 2:
		links[i].begin()
		aheads.append(WeightAhead.new(links[i], Weight.new({"desktop": true, "duel_mode": true, "seed": links[i].deal.seed, "arena": links[i].deal.arena, "map": links[i].deal.map}), i))
		wits.append(WeightBot.new(i, 5 + i, 0.8))
	var start := Time.get_ticks_usec()
	var next := [start, start + offset * 16667]
	while Time.get_ticks_usec() - start < secs * 1e6 and not (aheads[0].sim.over and aheads[1].sim.over and aheads[0].sure() and aheads[1].sure()) and a.state == WeightLink.READY and b.state == WeightLink.READY:
		for i in 2:
			if Time.get_ticks_usec() < next[i]: continue
			var w: WeightAhead = aheads[i]
			next[i] = maxi(next[i] + int(16667.0 / w.pace() * (1.0 if i == 0 else 0.998)), Time.get_ticks_usec() - 40000)
			var t := Time.get_ticks_usec()
			links[i].poll()
			var was := w.sim.over
			var went := w.tick(func() -> Array: return wits[i].think(w.sim))
			cost = maxi(cost, Time.get_ticks_usec() - t)
			outs[i] += w.sim.events.filter(func(e: Dictionary) -> bool: return e.e == "out").size()
			for s: Vector2 in w.slip: gap = maxf(gap, s.length())
			for k in w.slip.size(): w.slip[k] *= 0.8
			if not went and not was and links[1 - i].step > 0:
				stood[i] += 1
				run_[i] += 1
				worst = maxi(worst, run_[i])
			else: run_[i] = 0
		OS.delay_usec(200)
	var s0: Weight = aheads[0].sim
	var s1: Weight = aheads[1].sim
	return {"ticks": [s0.tick, s1.tick], "over": s0.over and s1.over, "same": s0.winner == s1.winner and a._marks.keys().filter(func(k: int) -> bool: return k <= mini(a.keep, b.keep) and b._marks.has(k) and b._marks[k] != a._marks[k]).is_empty() and not a._marks.is_empty(), "stood": stood, "worst": worst, "fixes": [aheads[0].fixes, aheads[1].fixes], "cost_ms": cost / 1000.0, "outs": outs, "early": "%.1f %.1f" % [a.early, b.early], "jump": "%.2f" % gap, "why": a.why + b.why}

func wait_(a: WeightLink, b: WeightLink, until: Callable, ms := 6000) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < ms:
		a.poll()
		b.poll()
		if until.call(): return true
		OS.delay_msec(2)
	return false

func pair(v := 36) -> Array:
	var a := Leaky.new()
	var b := Leaky.new()
	a.version = 36
	b.version = v
	a.mine = {"hero": 2, "ball": 1, "trick": 3, "spare": 11}
	b.mine = {"hero": 4, "ball": 0, "trick": -1, "spare": -1}
	ok("порт открылся", a.open(true) and b.open(false), a.why + b.why)
	return [a, b]

func _initialize() -> void:
	seed(7)
	for h: Array in [[100, -100, true, 4095, 2, 1, 1, 1, 255], [-7, 0, 0, Weight.CANCEL, 1, 0, 1, 0, 0], [0, 0, 0, -1, 0, 0, 0, 0, 1]]:
		var back := WeightLink.unwire(WeightLink.wire(h), 0)
		ok("ход пережил провод", back == h.map(func(x: Variant) -> int: return int(x)), back)
	var p := pair()
	var a: Leaky = p[0]
	var b: Leaky = p[1]
	ok("нашли друг друга", wait_(a, b, func() -> bool: return a.state == WeightLink.READY and b.state == WeightLink.READY), [a.state, b.state, b.why])
	ok("знают бойцов", a.theirs == b.mine and b.theirs == a.mine, [a.theirs, b.theirs])
	a.call_out(2, 5)
	ok("друг услышал вызов", wait_(a, b, func() -> bool: return b.bout == 1))
	ok("договорились об одном", a.deal == b.deal, [a.deal, b.deal])
	var junk := PacketPeerUDP.new()
	junk.set_dest_address("127.0.0.1", WeightLink.PORT)
	for k in 200:
		var z := PackedByteArray()
		for n in 1 + randi() % 90: z.append(randi() % 256)
		if randi() % 2: z[0] = 0xC7
		junk.put_packet(z)
	for how: Array in [["хороший Wi-Fi", 0.01, Vector2i(2, 9), 0, 0], ["Wi-Fi с рывками по 90 мс", 0.03, Vector2i(3, 25), 90, 6], ["треть потерь, дорога до 60 мс", 0.33, Vector2i(10, 60), 0, 12]]:
		if OS.get_cmdline_user_args().has("quick") and how[1] > 0.1: continue      # только замер
		for l: Leaky in [a, b]:
			l.drop = how[1]
			l.slow = how[2]
			l.spike = how[3]
		var r := duel(a, b, 75.0 if how[3] == 0 and how[1] > 0.1 else 14.0, how[4])
		print("      %s: %s" % [how[0], r])
		ok("%s: бой один и тот же" % how[0], r.same and r.why == "" and (r.over or r.ticks[0] > 600), r.why)
		ok("%s: не стоит" % how[0], r.stood[0] + r.stood[1] <= (30 if how[4] > 9 else 12), r.stood)
		if r.over: ok("выбывание объявлено по разу", r.outs[0] == r.outs[1] and r.outs[0] <= 1, r.outs)
		a.bout += 1
		b.bout = a.bout
		for l: Leaky in [a, b]: l.end()
	for l: Leaky in [a, b]: l.slow = Vector2i.ZERO
	a.begin()
	b.begin()
	for l: Leaky in [a, b]:
		l._marks[30] = 5
		l.keep = 60
	a.drop = 0.0
	b.drop = 0.0
	wait_(a, b, func() -> bool: return false, 150)
	b._marks[30] = 1
	ok("расхождение замечено", wait_(a, b, func() -> bool: return a.state == WeightLink.LOST or b.state == WeightLink.LOST) and (a.why + b.why).contains("разошлись"), a.why + b.why)
	a.close()
	b.close()
	p = pair(35)
	p[0].drop = 0.0
	ok("разные версии не сходятся", wait_(p[0], p[1], func() -> bool: return p[1].state == WeightLink.LOST) and p[1].why.contains("верси") and p[0].state == WeightLink.HOST, p[1].why)
	p[0].close()
	p = pair()
	wait_(p[0], p[1], func() -> bool: return p[0].state == WeightLink.READY and p[1].state == WeightLink.READY)
	p[1].drop = 0.0
	p[1].close()
	ok("друг вышел: видно сразу", wait_(p[0], p[0], func() -> bool: return p[0].state == WeightLink.LOST, 1500) and p[0].why == "Друг вышел", p[0].why)
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit(mini(bad, 1))
