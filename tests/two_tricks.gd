extends SceneTree
## Две способности на один запас: клавиши, общий перерыв, занятость, провод, запись боя, профиль.
## godot --headless -s tests/two_tricks.gd -- --fake={} --feed=
var bad := 0
func ok(what: String, yes: bool, info: Variant = "") -> void:
	if not yes: bad += 1
	print(("  да  " if yes else "  НЕТ ") + what + ("" if yes else "  <- %s" % [info]))

func make(a: int, b: int, uses := 3) -> Weight:
	var s := Weight.new({"desktop": true, "duel_mode": true, "seed": 3, "arena": 0, "map": 0, "blocks": false, "tricks": [a, 5], "spares": [b, -1], "trick_uses": uses, "trick_wait": 60})
	for i in s.cells.size(): s.cells[i] = Weight.FREE
	s.players[0].x = 50000; s.players[0].y = 45000
	s.players[0].uses = uses
	s.players[1].x = 110000; s.players[1].y = 45000
	return s

func run(s: Weight, n: int, feat := 0) -> Array:
	var got := []
	for k in n:
		s.step([[0, 0, 0, 0, 0, 0, 0, feat if k == 0 else 0, 8], [0, 0, 0, -1, 0, 0, 0, 0, 0]])
		got.append_array(s.events.filter(func(e: Dictionary) -> bool: return e.e == "trick" and e.p == 0).map(func(e: Dictionary) -> int: return e.kind))
	return got

func _initialize() -> void:
	var s := make(Trick.TAR, Trick.ICE)
	var p := s.players[0]
	ok("Q пускает вторую", run(s, 30, 5) == [Trick.ICE], p.trick)
	ok("заряд ушёл из общего запаса", p.uses == 2, p.uses)
	ok("перерыв общий: F сразу не сработает", run(s, 20, 1) == [], p.trick_cd)
	run(s, 60)
	ok("после перерыва F пускает первую", run(s, 30, 1) == [Trick.TAR], p.trick)
	run(s, 70)
	run(s, 70, 5)
	ok("заряды кончились на обе", p.uses == 0 and run(s, 20, 1) == [] and run(s, 20, 5) == [], p.uses)
	s = make(Trick.FIRE, Trick.TAR)
	p = s.players[0]
	s.step([[0, 0, 1, 0, 0, 0, 0, 0, 0], [0, 0, 0, -1, 0, 0, 0]])
	run(s, 1)
	s._throw(p, false) if p.core >= 0 else null
	run(s, 2, 1)
	var busy := p.armed > 0 or p.casting > 0
	ok("пока первая заряжена, Q ждёт", busy and not Trick.turn(p, 1) and p.trick == Trick.FIRE, [p.armed, p.casting])
	s = make(Trick.MARK, Trick.TAR)
	p = s.players[0]
	run(s, 40, 1)
	run(s, 70, 5)
	ok("метка ждёт второго F и после Q", not (Trick.peek(p, 0, Trick.again.bind(s, p)) as Dictionary).is_empty(), s.tricks)
	s = make(Trick.TAR, -1)
	ok("одна способность: Q молчит", run(s, 30, 5) == [] and s.players[0].uses == 3)
	s = make(Trick.TAR, Trick.ICE)
	p = s.players[0]
	Trick.peek(p, 1, func() -> int: return 0)
	ok("вопрос про Q ничего не меняет", p.trick == Trick.TAR and p.slot == 0)
	var tape := WeightReplay.new(s)
	for v in [0, 1, 2, 5, 6]:
		var h := [0, 0, 0, 7, 0, 0, 0, v, 9]
		ok("провод несёт %d" % v, WeightLink.unwire(WeightLink.wire(h), 0)[7] == v, WeightLink.unwire(WeightLink.wire(h), 0))
		tape.capture([h, h], [])
		ok("запись несёт %d" % v, tape.commands(tape.count() - 1)[1][7] == v, tape.commands(tape.count() - 1))
	var z := WeightLadder.new()
	z.keep = false
	z.full = true
	z.trick = 2
	z.spare = 4
	z.put(4, 0)
	ok("своя же с другой клавиши: меняются местами", z.trick == 4 and z.spare == 2, [z.trick, z.spare])
	z.put(9, 1)
	ok("новая на Q", z.trick == 4 and z.spare == 9, [z.trick, z.spare])
	z.spare = -1
	z.place(7)
	ok("новая ложится на пустую", z.trick == 4 and z.spare == 7, [z.trick, z.spare])
	var y := WeightLadder.new()
	y.keep = false
	y.unpack(z.pack())
	ok("запись помнит обе", y.trick == 4 and y.spare == 7, [y.trick, y.spare])
	var old: Dictionary = JSON.parse_string(z.pack())
	old.erase("spare")
	y = WeightLadder.new()
	y.keep = false
	y.unpack(JSON.stringify(old))
	ok("старая запись: вторая нашлась сама", y.trick == 4 and y.second() >= 0, y.spare)
	var used := [0, 0]
	for m in 6:
		s = Weight.new({"desktop": true, "duel_mode": true, "seed": 50 + m, "arena": m % 5, "map": 1, "tricks": [Trick.HOOK, Trick.PULSE], "spares": [Trick.TAR, Trick.SNARE]})
		var b := [WeightBot.new(0, m, 0.9), WeightBot.new(1, m + 9, 0.9)]
		while not s.over and s.tick < 9000:
			s.step(b.map(func(q: WeightBot) -> Array: return q.think(s)))
			for e: Dictionary in s.events: if e.e == "trick": used[int(e.kind in [Trick.TAR, Trick.SNARE])] += 1
	ok("боты пользуются обеими", used[0] > 0 and used[1] > 0, used)
	print("      первой %d, второй %d" % used)
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit(mini(bad, 1))
