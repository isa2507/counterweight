extends SceneTree
## События арен: видно за пять секунд, бьют один раз и где показано, следы остаются. godot --headless -s tests/omen_rules.gd
const U := Weight.U
var bad := 0
func ok(what: String, yes: bool, info = "") -> void:
	if not yes: bad += 1
	print(("  да  " if yes else "НЕТ  ") + what + ("" if yes else "  <- %s" % [info]))

func _init() -> void:
	_run.call_deferred()

func idle(n := 8) -> Array: return range(n).map(func(_i): return Weight.NONE)

func field(arena: int, map := 0, seed_ := 5, second := false) -> Weight:
	var s := Weight.new({"desktop": true, "big": 2, "arena": arena, "map": map, "seed": seed_, "giant": []})
	s.rules.supply = [999999, 999999]
	if second: s.omens = 1
	s.tick = int(s.rules.omens[1 if second else 0]) - 1
	for p in s.players: p.safe = 0
	return s

func run(s: Weight, n: int, inp = null) -> Array:
	var out := []
	for i in n:
		s.step(idle() if inp == null else inp.call(s))
		for e: Dictionary in s.events: out.append(e.merged({"at": s.tick}))
	return out

func has(ev: Array, name_: String) -> int: return ev.filter(func(e): return e.e == name_).size()

func put(s: Weight, i: int, x: int, y: int) -> void:
	s.players[i].x = x
	s.players[i].y = y
	s.cores[i].x = x
	s.cores[i].y = y
	s.cores[i].state = Weight.HOME

## Ставит бойца в первую клетку первой части события.
func bait(s: Weight, i: int, part := 0) -> int:
	var c: int = s.omen.parts[part].cells[0]
	if s.omen.kind == Happening.TRAIN: c = s.omen.parts[part].cells[s.omen.parts[part].cells.size() / 2 + 3]
	put(s, i, s.mid(c).x, s.mid(c).y)
	s.cells[c] = Weight.FREE
	return c

func _run() -> void:
	const NAMES := ["горн", "котельная", "цех", "порт", "лёд"]
	for a in 5:
		var fair := true
		var room := true
		var twice := 0
		for m in 24:
			var second := m % 2 == 1
			var s := field(a, m % 3, 100 + m, second)
			run(s, 1)
			if s.omen == null or s.omen.parts.is_empty():
				room = false
				continue
			twice += 1
			var all := {}
			for p: Dictionary in s.omen.parts: for i: int in p.cells: all[i] = true
			for i: int in all:
				if a != Happening.TRAIN: for q: Vector2i in s.mirrors(Vector2i(i % s.W, i / s.W)): if not all.has(q.y * s.W + q.x): fair = false
				if i == s.HUB: fair = false
				if a != Happening.TRAIN and s.forges.has(i): fair = false
		ok("%s: место находится всегда" % NAMES[a], room and twice == 24, twice)
		ok("%s: четыре четверти в равных условиях, центр и плиты целы" % NAMES[a], fair)

		# предупреждение и удар
		var s := field(a)
		run(s, 1)
		var c := bait(s, 0)
		var hp := s.players[0].hp
		var ev := run(s, Happening.WARN - 2)
		ok("%s: пять секунд никого не трогает" % NAMES[a], s.players[0].hp == hp and has(ev, "strike") == 0, s.players[0].hp)
		ev = run(s, 150)
		ok("%s: кто остался, теряет %d" % [NAMES[a], Happening.HURT[a]], hp - s.players[0].hp == Happening.HURT[a] or a == Happening.LAVA and hp - s.players[0].hp in [1, 2, 3], hp - s.players[0].hp)
		ok("%s: стоит на полу, а не внутри железа" % NAMES[a], not s._blocked(s.players[0].x, s.players[0].y), [s.players[0].x, s.players[0].y])
		ev += run(s, 1500)
		ok("%s: заканчивается само" % NAMES[a], s.omen == null)
		match a:
			Happening.CRANE:
				ok("порт: контейнеры остались укрытием", s.boxes.size() >= 2 and s.cells[c] == Weight.PILLAR, s.boxes)
				s._clear(c)
				ok("порт: контейнер рушится целиком", s.cells[c + 1] == Weight.FREE and s.cells[c + 2] == Weight.FREE)
			Happening.ICE:
				ok("лёд: осталась дыра, ходить нельзя", s.cells[c] == Weight.HOLE and s._blocked(s.mid(c).x, s.mid(c).y))
				var m := s.mid(c)
				ok("лёд: ядро летит над дырой", s.cast(m.x - 3 * U, m.y, 3 * U, 0).z != c)
			Happening.TRAIN:
				var rows: Rect2i = s.omen.parts[0].rect if s.omen != null else Rect2i()
				ok("цех: груз с хвоста", has(ev, "dropped") >= 2, has(ev, "dropped"))
	# сбитый в дыру проваливается, цепь вытаскивает
	var s := field(Happening.ICE)
	run(s, 700)
	var hole := -1
	for i in s.cells.size():
		if s.cells[i] == Weight.HOLE and s.cells[i - 1] != Weight.HOLE and hole < 0: hole = i
	for x in range(1, 7): s.cells[hole - x] = Weight.FREE
	put(s, 0, s.mid(hole).x - 12000, s.mid(hole).y)
	s.players[0].safe = 0
	var hp := s.players[0].hp
	s._hit(s.players[0], 1, 1, "fly", 1000, 0, s.players[0].x, s.players[0].y, 0, 0, 2)
	var ev := run(s, 80)
	ok("сбитый в дыру теряет ещё одно и вылезает на целый пол", hp - s.players[0].hp == 2 and s.players[0].alive and not s._blocked(s.players[0].x, s.players[0].y) and ev.any(func(e): return e.e == "hit" and e.how == "fall" and e.by == 1), [hp - s.players[0].hp, s.players[0].x, s.players[0].y])
	# очередь: великан и событие вместе не бывают
	s = Weight.new({"desktop": true, "big": 2, "arena": 3, "map": 0, "seed": 3})
	s.rules.press = [900, 910, 920, 930]
	s.rules.limit = 1000
	s.rules.supply = [999999, 999999]
	var both := 0
	var started := []
	for t in 260 * 60:
		s.step(idle())
		for p in s.players:
			p.hp = 5
			p.alive = true
		if s.omen != null and (s.giant != null or s.coming() >= 0): both += 1
		if s.events.any(func(e): return e.e == "omen"): started.append(s.tick / 60)
	ok("одно за раз, два события за матч", both == 0 and started.size() == 2, [both, started])
	print("ИТОГ: %s" % ("всё да" if bad == 0 else "%d НЕТ" % bad))
	quit(1 if bad else 0)
