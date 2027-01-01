extends SceneTree
## «Попробовать»: каждое задание туториала выполнимо. За игрока играет ученик: делает ровно то, что написано в шаге, и не идеально быстро.
const L := preload("res://weight/lessons.gd")
var bad := 0
func ok(name_: String, good: bool, got: Variant = "") -> void:
	print("  %s %s%s" % ["да " if good else "НЕТ", name_, "" if good else "  <- %s" % str(got)])
	if not good: bad += 1

func _initialize() -> void:
	var u := Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return not a.begins_with("--"))
	var n := -1
	for l: Dictionary in L.all():
		n += 1
		if u.size() == 2 and n % int(u[1]) != int(u[0]): continue
		if u.size() == 1 and u[0] != l.id: continue
		for arena in ([0, 1, 2, 3, 4] if l.part == 5 else [n % 5]):
			var q := WeightPractice.new(l, arena)
			var s := q.field()
			var t := 0
			var fails := 0
			var stuck := 0
			while not q.done() and t < 60 * 90:
				t += 1
				if s.over and s.coast(): continue
				if q.stale:
					s = q.field()
					continue
				s.step([student(s, q, t), q.foe(s)])
				q.watch(s)
				if q.word != "" and not q.good: fails += 1
				q.word = ""
				if u.size() == 1:
					var out := s.events.map(func(e: Dictionary) -> String: return "%s:%s%s" % [e.e, e.get("p", "-"), "(%s)" % e.how if e.has("how") else ""])
					if not out.is_empty(): print(t, " шаг ", q.step, " ", ", ".join(out))
			ok("%s, арена %d: %d из %d за %d с, сорвалось %d" % [l.name, arena, q.got, q.need(), t / 60, fails], q.done(), "шаг %d: %s" % [q.step, q.say()])
	print("ИТОГ: " + ("всё прошло" if bad == 0 else "ошибок %d" % bad))
	quit(mini(bad, 1))

## Ученик читает шаг: какое событие нужно - то и делает.
func student(s: Weight, q: WeightPractice, t: int) -> Array:
	if q.step >= q.task.steps.size(): return _safe(s, q)
	var me := s.players[0]
	var foe := s.players[1]
	var c := s.cores[0]
	var a := L.to(s, 0, 1)
	var what: String = q.task.steps[q.step][0]
	var need: Dictionary = q.task.steps[q.step][2] if q.task.steps[q.step].size() > 2 else {}
	match q.lesson.id:
		"yank":
			if q.step == 0: return L.tap(s, 0, a + 230)
			var spot := _behind(s)
			var go := _to(s, spot.x, spot.y)
			return [go[0], go[1], int(c.state == Weight.LIE and t % 2 == 0), a, 0, 0, 0, 0]
		"around":
			if q.step == 0: return L.tap(s, 0, a + 420)
			if q.step == 1:
				if c.state != Weight.FLY: return L.go()
				var spot := _behind(s)
				return _dash(s, spot.x, spot.y)
			return L.hit(c.state == Weight.LIE and me.dash == 0 and t % 2 == 0, a)
		"catch":
			return L.guard(L.near_ball(s, 0, 1) < 9800, L.ball(s, 0, 1) if s.cores[1].state == Weight.FLY else a)
		"feint":
			if q.step == 0:
				if foe.grab > 0 or c.state == Weight.HOLD and c.wound > 30: return L.also(L.hit(false, a), 4, int(c.state == Weight.HOLD))
				return L.hit(foe.grab == 0 and me.recover == 0 and foe.grab_cd == 0, a)
			return L.tap(s, 0, a)
		"bash":
			if q.step == 0:
				if L.gap(s, 0, 1) > 14300: return L.also(L.stalk(s, 0, 1, 1.3), 3, a)
				return L.also(L.guard(true, a), 4, 2 if me.grab > 0 and me.grab < 92 else 1)
			return L.tap(s, 0, a)
		"sham":
			if q.step == 0: return L.also(L.go(0, 0), 7, 2 if Trick.can(s, me) and t % 3 == 0 else 0)
			if q.step == 1: return L.also(L.go(), 3, a)
		"slam": return [0, 0, int(c.state == Weight.HOME or c.state == Weight.HOLD and c.heat < 2750), a, 0, 0, 0, 0] if absi(me.y - foe.y) < 2000 and me.x > foe.x - 22000 else _to(s, foe.x - 18000, foe.y)
		"trip":
			if q.step == 0: return L.tap(s, 0, 0) if absi(me.x - s.mid(s.HUB).x + 19000) < 2500 and foe.y < me.y - 6000 else L.walk(s, 0, -1.9, 0.6)
			return L.go(-100, 0)
		"sled":
			if me.x < s.mid(s.HUB).x - 20500: return L.go(100)
			return L.guard(true, 0) if me.grab == 0 or me.grab > 92 else L.also(L.guard(true, 0), 4, 2)
		"trick_%d" % Trick.KICK:
			if c.state == Weight.HOME and q.step == 0: return L.tap(s, 0, a + 330)
			return L.trick(Trick.can(s, me) and t % 3 == 0, a)
		"trick_%d" % Trick.MARK:
			if q.step == 2 or q.step == 0: return L.trick(t % 3 == 0 and (q.step == 2 or Trick.can(s, me)), a)
		"trick_%d" % Trick.VEIL: return L.trick(s.cores[1].state == Weight.HOLD and s.cores[1].heat > 2000 and Trick.can(s, me), a)
		"trick_%d" % Trick.CHARGE, "trick_%d" % Trick.MAGNET, "trick_%d" % Trick.TAR:
			if q.step == 0: return L.throw_(Trick.can(s, me) and t % 3 == 0, a, L.gap(s, 0, 1) / 10000.0)
			if q.lesson.trick == Trick.CHARGE: return L.trick(t % 30 == 0, a)
		"trick_%d" % Trick.HATCH:
			if q.step == 0: return L.throw_(t % 3 == 0, 0, 1.6)
			if q.step == 1: return L.throw_(t % 3 == 0 and q.t > 30, Weight.angle(26, -20), 3.3)
			return L.tap(s, 0, 0)
		"trick_%d" % Trick.DRILL: return L.trick(t % 3 == 0, a)
		"trick_%d" % Trick.CARRY: return L.trick(t % 3 == 0, a) if L.gap(s, 0, 1) < 26000 and absi(me.y - foe.y) < 2500 else _to(s, foe.x - 20000, foe.y)
		"crates":
			if not s.items.is_empty(): return _to(s, s.items[0].x, s.items[0].y)
			for i in s.cells.size():
				if s.cells[i] != Weight.CRATE and s.cells[i] != Weight.IRON: continue
				var m := s.mid(i)
				var d := Weight.root((m.x - me.x) * (m.x - me.x) + (m.y - me.y) * (m.y - me.y))
				var face := Weight.angle(m.x - me.x, m.y - me.y)
				if d > 26000: return L.also(_to(s, m.x, m.y), 3, face)
				return L.tap(s, 0, face)
			return L.go()
		"boiler":
			var i := s.cells.find(Weight.BOILER)
			if q.step == 0 and i >= 0:
				var m := s.mid(i)
				return L.tap(s, 0, Weight.angle(m.x - me.x, m.y - me.y))
			return L.walk(s, 0, -2.4, -1.6)
		"trap": return L.walk(s, 0, 0, 0) if q.step == 0 and t % 260 < 130 and q.pend == 0 else L.walk(s, 0, -2.6, 0)
		"plate": return L.walk(s, 0, 0, 0)
		"omen": return _safe(s, q)
		"final": return L.walk(s, 0, 0.0, 0.0)
		"giant":
			var g := s.giant
			if g == null: return L.go()
			var to := Weight.angle(g.x - me.x, g.y - me.y)
			if g.state == Giant.FIST: return L.dash(g.t < 14 and s.can_dash(me), 100 if me.x < g.x else -100, -70, to)
			var back := g.face + Weight.N / 2
			var x := g.x + Weight.co(back) * 24000 / Weight.ONE
			var y := g.y + Weight.si(back) * 24000 / Weight.ONE
			var side := Weight.turn(Weight.angle(me.x - g.x, me.y - g.y) - back)
			if absi(side) > 900:                       # сначала в обход, не сквозь него
				var mid_ := Weight.angle(me.x - g.x, me.y - g.y) - signi(side) * 600
				x = g.x + Weight.co(mid_) * 27000 / Weight.ONE
				y = g.y + Weight.si(mid_) * 27000 / Weight.ONE
			var go := _to(s, x, y)
			return L.also(L.also(go, 2, int(c.state == Weight.HOME or c.heat < 2750 or not g.behind(me.x, me.y))), 3, to)
	match what:
		"hit:1":
			if need.get("mid", false): return L.tap(s, 0, a, s.cores[1].state == Weight.HOLD)
			if need.get("bank", 0) > 0: return L.trick(me.trick_cd == 0 and me.casting == 0 and t % 3 == 0, Weight.angle(2500, -1200))
			var want := int(need.get("power", 1))
			if q.lesson.id == "pin": want = 3
			var heat: int = [0, 0, 2750, 7250][want]
			var way := L.stalk(s, 0, 1, 2.8 if want < 3 else 3.6)
			if q.lesson.id == "pull" and c.warm <= 0 and c.state == Weight.HOME: return L.tap(s, 0, a)
			if want == 1: return L.also(L.also(L.tap(s, 0, L.lead(s, 0, 1, 470), L.gap(s, 0, 1) < 34000), 0, way[0]), 1, way[1])
			return [way[0], way[1], int(c.state == Weight.HOME or c.state == Weight.HOLD and (c.heat < heat or foe.dash > 0 or L.gap(s, 0, 1) > 38000)), L.lead(s, 0, 1, 545 if want == 2 else 640, 0), 0, 0, 0, 0]
		"unshield:1":
			var hits := foe.wear > 0
			var heat := 0 if hits else 2750
			var way := L.stalk(s, 0, 1, 2.8)
			return [way[0], way[1], int(foe.grab > 0 and (c.state == Weight.HOME or c.state == Weight.HOLD and c.heat < heat)), a, 0, 0, 0, 0]
		"throw:1": return L.also(L.walk(s, 0, q.at()[0].x, q.at()[0].y), 3, a)
		"dash:0":
			if L.near_ball(s, 0, 1) < 13500 and s.can_dash(me): return L.dash(true, 0, -100 if me.y > s.mid(s.HUB).y else 100, a)
			return L.also(L.walk(s, 0, q.at()[0].x, q.at()[0].y), 3, a)
		"guard:0": return L.guard(s.cores[1].state in [Weight.HOLD, Weight.FLY] and me.grab_cd == 0, a)
		"clash:0":
			var heat := 2750
			return L.hit(c.state == Weight.HOME and s.cores[1].state == Weight.HOME or c.state == Weight.HOLD and (c.heat < heat or L.near_ball(s, 0, 1) == 1 << 30), a)
		"dash:1": return L.hit(c.state == Weight.HOME or c.state == Weight.HOLD, a)
		"pull:0":
			if c.state == Weight.HOME and me.pull == 0: return L.tap(s, 0, 0)
			return L.also(L.also(L.go(), 3, 0), 5, int(s.can_pull(me) and t % 3 == 0))
		"mirror:0": return L.trick(L.near_ball(s, 0, 1) < 15500, a)
		"shoved:1": return L.trick(L.gap(s, 0, 1) < 22000 and t % 3 == 0, a)
		"throw:0": return L.tap(s, 0, a + 278)
		"jolt:1": return L.also(L.trick(t % 3 == 0 and me.casting == 0, a), 1, 100 if Weight.turn(a - L.ball(s, 0, 0)) > 0 else -100)
		"bounce:-1": return L.also(L.go(), 3, a)
		"snared:1": return L.also(L.walk(s, 0, -3.6, 0), 2, 1)
		"trick_go:0", "slab:0", "swap:0", "caught:1", "ignite:1", "trick:0", "decoy_off:0": return L.trick(me.trick_cd == 0 and me.casting == 0 and t % 3 == 0, L.lead(s, 0, 1, {Trick.HOOK: 1050, Trick.LINK: 960, Trick.TRIPLE: 600}.get(me.trick, 780), 10))
	return L.go()

## Где встать, чтобы враг был между мной и тем местом, куда упадёт ядро.
func _behind(s: Weight) -> Vector2i:
	var c := s.cores[0]
	var foe := s.players[1]
	var x := foe.x - c.x - Weight.co(c.ang) * c.left / Weight.ONE
	var y := foe.y - c.y - Weight.si(c.ang) * c.left / Weight.ONE
	var d := maxi(1, Weight.root(x * x + y * y))
	return Vector2i(foe.x + x * 18000 / d, foe.y + y * 18000 / d)

## Прочь с того, что краснеет: к ближайшей чистой клетке.
func _safe(s: Weight, _q: WeightPractice) -> Array:
	if s.omen == null: return L.go()
	var me := s.players[0]
	var best := 1 << 60
	var out := s.mid(s.cell(me.x, me.y))
	for i in s.cells.size():
		var m := s.mid(i)
		var clear := true
		for p: Dictionary in s.omen.parts:
			for k: int in p.cells: if absi(s.mid(k).x - m.x) <= 10000 and absi(s.mid(k).y - m.y) <= 10000: clear = false
		var d := (m.x - me.x) * (m.x - me.x) + (m.y - me.y) * (m.y - me.y)
		if clear and s.cells[i] == Weight.FREE and d < best:
			best = d
			out = m
	return _to(s, out.x, out.y)

func _to(s: Weight, x: int, y: int) -> Array:
	var dx := x - s.players[0].x
	var dy := y - s.players[0].y
	var d := Weight.root(dx * dx + dy * dy)
	return L.go() if d < 700 else L.go(dx * 100 / d, dy * 100 / d)

func _dash(s: Weight, x: int, y: int) -> Array:
	var w := _to(s, x, y)
	return L.dash(true, w[0], w[1], L.to(s, 0, 1))
