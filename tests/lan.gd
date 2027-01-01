extends SceneTree
## Дуэль по сети: встреча, потери пакетов, одинаковый бой у обоих, чужой мусор, разные версии, обрыв.
## godot --headless --fixed-fps 60 -s tests/lan.gd -- --fake={} --feed=
var bad := 0
func ok(what: String, yes: bool, info: Variant = "") -> void:
	if not yes: bad += 1
	print(("  да  " if yes else "  НЕТ ") + what + ("" if yes else "  <- %s" % [info]))

class Leaky extends WeightLink:       # теряет каждый третий пакет
	var drop := 0.33
	func _send(b: PackedByteArray, to := _to, port := _port) -> void:
		if randf() >= drop: super(b, to, port)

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
	a.mine = {"hero": 2, "ball": 1, "trick": 3}
	b.mine = {"hero": 4, "ball": 0, "trick": -1}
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
	var sims := []
	var wits := []
	var links := [a, b]
	for l: WeightLink in links:
		l.begin()
		sims.append(Weight.new({"desktop": true, "duel_mode": true, "seed": l.deal.seed, "arena": l.deal.arena, "map": l.deal.map}))
	for i in 2: wits.append(WeightBot.new(i, 5 + i, 0.8))
	var junk := PacketPeerUDP.new()
	junk.set_dest_address("127.0.0.1", WeightLink.PORT)
	var stalls := 0
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 40000 and not (sims[0].over and sims[1].over) and a.state == WeightLink.READY and b.state == WeightLink.READY:
		for i in 2:
			links[i].poll()
			if sims[i].over: continue
			if links[i].wants(): links[i].push(wits[i].think(sims[i]))
			if links[i].ready():
				var m: Array = links[i].moves()
				sims[i].step(m if i == 0 else [m[1], m[0]])
				links[i].mark(sims[i])
			else: stalls += 1
		if randi() % 20 == 0:
			var z := PackedByteArray()
			for n in randi() % 90: z.append(randi() % 256)
			if z.size() > 0 and randi() % 2: z[0] = 0xC7
			junk.put_packet(z)
		OS.delay_usec(300)
	ok("бой доигран при потере трети пакетов", sims[0].over and sims[1].over, [sims[0].tick, sims[1].tick, a.why, b.why])
	ok("бой у обоих один и тот же", sims[0].tick == sims[1].tick and sims[0].winner == sims[1].winner and a._marks == b._marks and a._marks.size() > 4, [sims[0].tick, sims[1].tick])
	print("      тиков %d, ждали %d" % [sims[0].tick, stalls])
	a.drop = 0.0
	b.drop = 0.0
	wait_(a, b, func() -> bool: return false, 150)
	b._marks[a._marks.keys().max()] = 1
	b._marks.erase(b._marks.keys().max() + 30)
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
