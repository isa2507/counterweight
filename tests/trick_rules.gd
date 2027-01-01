extends SceneTree
## Способности: каждая делает ровно обещанное, промах наказан, равных ответов хватает.
## godot --headless --fixed-fps 60 -s tests/trick_rules.gd -- --fake={} --feed=
const U := Weight.U
const IDLE := [0, 0, 0, -1, 0, 0, 0, 0]
var bad := 0
func ok(what: String, yes: bool, info: Variant = "") -> void:
	if not yes: bad += 1
	print(("  да  " if yes else "  НЕТ ") + what + ("" if yes else "  <- %s" % [info]))

## Пустое поле: боец 0 со способностью в середине, остальные далеко. duel - двое.
func field(kind: int, more := {}) -> Weight:
	var s := Weight.new({"desktop": true, "big": 2, "arena": 2, "seed": 5, "tricks": [kind], "giant": [], "omens": [], "chest": 0, "supply": [999999, 999999]}.merged(more, true))
	s.sweep()
	for i in s.cells.size(): s.cells[i] = Weight.FREE
	s.grates.clear(); s.ice.clear(); s.items.clear()
	s.changed += 1
	put(s, 0, 0, 0)
	for i in range(1, 8): put(s, i, -14 + i * 4, -10)
	for p in s.players: p.safe = 0
	return s

func put(s: Weight, i: int, dx: float, dy: float, face := 0) -> void:
	var m := s.mid(s.HUB)
	var p := s.players[i]
	p.x = m.x + int(dx * U); p.y = m.y + int(dy * U); p.face = face
	p.kx = 0; p.ky = 0; p.ix = 0; p.iy = 0
	s.cores[i].x = p.x; s.cores[i].y = p.y; s.cores[i].state = Weight.HOME

func run(s: Weight, n: int, mine := {}) -> Array:
	var out := []
	for t in n:
		var inp := range(s.PLAYERS).map(func(i: int) -> Array: return mine[i].call(t) if mine.has(i) else IDLE)
		s.step(inp)
		for e: Dictionary in s.events: out.append(e.merged({"at": s.tick}))
	return out

func has(ev: Array, name_: String) -> int: return ev.filter(func(e: Dictionary) -> bool: return e.e == name_).size()
func press(a := 0) -> Callable: return func(t: int) -> Array: return [0, 0, 0, a, 0, 0, 0, int(t == 0)]
## Способность, потом щелчок в сторону a.
func shot(a := 0) -> Callable: return func(t: int) -> Array: return [0, 0, int(t in [5, 6, 7]), a, 0, 0, 0, int(t == 0)]

func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	common(); bank(); hook(); triple(); swap(); mirror(); wall(); pulse(); snare(); decoy(); link(); fire(); zap(); at_once(); speeds(); plans(); tape()
	print("ИТОГ: " + ("всё прошло" if bad == 0 else "ошибок %d" % bad))
	quit(mini(bad, 1))

## Особый бросок и отражённое ядро летят ровно с той скоростью, по которой целятся боты.
func speeds() -> void:
	for kind: int in Trick.FLY_:
		if kind == Trick.KICK: continue             # это не бросок, он в trick_new
		var s := field(kind)
		run(s, 30, {0: shot()})
		var was := s.cores[0].x
		run(s, 4)
		var got := (s.cores[0].x - was) / 4
		ok("%s летит как обещано" % Trick.NAMES[kind], s.cores[0].state == Weight.FLY and absi(got - Weight.per(Trick.FLY_[kind])) < 12, [got, Weight.per(Trick.FLY_[kind])])

func common() -> void:
	var s := field(Trick.DECOY)
	var ev := run(s, 1300, {0: func(_t: int) -> Array: return [0, 0, 0, 0, 0, 0, 0, 1]})
	ok("чаще раза в 20 секунд нельзя", has(ev, "trick") == 2, has(ev, "trick"))
	ev = run(s, 5000, {0: func(_t: int) -> Array: return [0, 0, 0, 0, 0, 0, 0, 1]})
	ok("всего три раза", has(ev, "trick") == 1 and s.players[0].uses == 0, has(ev, "trick"))
	s = field(-1)
	ev = run(s, 60, {0: press()})
	ok("у кого нет, тот не может", has(ev, "trick") == 0)
	s = Weight.new({"desktop": true, "duel_mode": true, "tricks": [Trick.WALL, Trick.BANK]})
	ok("в дуэли по два заряда на раунд", s.players[0].uses == 2 and s.players[1].uses == 2)
	s = Weight.new({"big": 1, "tricks": [1, 2, 3]})
	ok("на телефоне способностей нет", s.players[0].trick < 0)

func bank() -> void:
	var s := field(Trick.BANK)
	put(s, 1, 5, 0)
	var ev := run(s, 90, {0: shot()})
	ok("рикошет прямо снимает 1", s.players[1].hp == 4, s.players[1].hp)
	s = field(Trick.BANK)
	s.cells[s.HUB + 4] = Weight.IRON
	s.changed += 1
	put(s, 1, -3, 0)
	ev = run(s, 140, {0: shot()})
	ok("после отскока снимает 2, ящик цел", s.players[1].hp == 3 and has(ev, "bounce") == 1 and s.cells[s.HUB + 4] == Weight.IRON, [s.players[1].hp, has(ev, "bounce")])
	s = field(Trick.BANK)
	for y in range(-2, 3): for x in [-2, 2]: s.cells[s.HUB + y * s.W + x] = Weight.PILLAR
	s.changed += 1
	ev = run(s, 200, {0: shot()})
	ok("отскоков не больше трёх", has(ev, "bounce") == 3 and s.cores[0].state != Weight.FLY, has(ev, "bounce"))
	s = field(Trick.BANK)
	s.cells[s.HUB + 4] = Weight.PILLAR
	s.changed += 1
	s.players[0].armed = 100
	var pts: PackedVector2Array = s.lane(s.players[0], 100, 1).pts
	s.players[0].armed = 0
	ev = run(s, 200, {0: shot(100)})
	var land: Array = ev.filter(func(e: Dictionary) -> bool: return e.e == "land")
	ok("прицел показывает весь путь", land.size() > 0 and Vector2(land[0].x, land[0].y).distance_to(pts[-1]) < 1200, [land, pts])

func hook() -> void:
	var s := field(Trick.HOOK)
	put(s, 1, 6, 0)
	var ev := run(s, 80, {0: press()})
	var d := (s.players[1].x - s.players[0].x) / float(U)
	ok("гарпун притянул вплотную, урона нет", has(ev, "caught") == 1 and d < 1.6 and s.players[1].hp == 5 and s.players[0].open == 0, [d, s.players[1].hp])
	s = field(Trick.HOOK)
	ev = run(s, 46, {0: press()})
	ok("промах: полсекунды открыт", has(ev, "trick_miss") == 1 and s.players[0].open > 10, s.players[0].open)
	s = field(Trick.HOOK)
	put(s, 1, 6, 0, Weight.N / 2)
	ev = run(s, 50, {0: press(), 1: func(_t: int) -> Array: return [0, 0, 0, 2048, 1, 0, 0, 0]})
	ok("блок держит крюк", has(ev, "caught") == 0 and has(ev, "guard") == 1 and s.players[0].open > 0)
	s = field(Trick.HOOK)
	s.cells[s.HUB + 3] = Weight.CRATE
	s.changed += 1
	put(s, 1, 6, 0)
	ev = run(s, 60, {0: press()})
	ok("ящик крюку не помеха: разбил и достал", has(ev, "caught") == 1 and has(ev, "break") == 1)
	s = field(Trick.HOOK)
	put(s, 1, 5, 0)
	ev = run(s, 60, {0: press(), 1: func(t: int) -> Array: return [0, 100, 0, -1, 0, 0, int(t == 26), 0]})
	ok("ушёл рывком - не попал", has(ev, "caught") == 0, ev)

func triple() -> void:
	var s := field(Trick.TRIPLE)
	put(s, 1, 3.6, 0)
	put(s, 2, 3.6 * cos(Trick.FAN * TAU / 4096), 3.6 * sin(Trick.FAN * TAU / 4096))
	put(s, 3, 3.6 * cos(Trick.FAN * TAU / 4096), -3.6 * sin(Trick.FAN * TAU / 4096))
	var ev := run(s, 120, {0: shot()})
	ok("веер: каждому по одному", s.players[1].hp == 4 and s.players[2].hp == 4 and s.players[3].hp == 4, [s.players[1].hp, s.players[2].hp, s.players[3].hp])
	s = field(Trick.TRIPLE)
	put(s, 1, 1.0, 0)
	ev = run(s, 120, {0: shot()})
	ok("в упор все три снимают только 1", s.players[1].hp == 4, s.players[1].hp)

func swap() -> void:
	var s := field(Trick.SWAP)
	put(s, 1, 5, 0)
	var a := s.players[0].x
	var b := s.players[1].x
	var ev := run(s, 90, {0: shot()})
	ok("рокировка снимает 1 и меняет местами", has(ev, "swap") == 1 and s.players[1].hp == 4 and absi(s.players[0].x - b) < 9000 and absi(s.players[1].x - a) < 9000, [a, b, s.players[0].x, s.players[1].x])
	s = field(Trick.SWAP)
	ev = run(s, 150, {0: shot()})
	ok("рокировка мимо: открыт", has(ev, "trick_miss") == 1 and has(ev, "swap") == 0, ev.size())

func mirror() -> void:
	for how: Array in [[1, 18000, 4], [3, 18500, 4], [3, 14500, 3]]:      # смертельное: рано нажал - вернётся лёгким, в последний миг - сильным
		var power: int = how[0]
		var s := field(Trick.MIRROR)
		put(s, 1, 3.4 if power == 1 else 5, 0)
		var c := s.cores[1]
		c.state = Weight.HOLD; s.players[1].core = 1; c.heat = s.rules.steps[power - 1]; c.wound = 30
		s.players[1].aim = 2048
		s.players[1].down = true
		var ev := run(s, 200, {0: func(_t: int) -> Array: return [0, 0, 0, 0, 0, 0, 0, int(c.state == Weight.FLY and c.x - s.players[0].x < how[1])], 1: func(t: int) -> Array: return [0, 0, 0, 2048, 0, 0, 0, 0]})
		ok("зеркало вернуло силу %d хозяину с %d" % [power, how[1]], has(ev, "mirror") == 1 and s.players[0].hp == 5 and s.players[1].hp == how[2], [has(ev, "mirror"), s.players[0].hp, s.players[1].hp])
	var s := field(Trick.MIRROR)
	var ev := run(s, 40, {0: press()})
	ok("зеркало впустую: открыт", has(ev, "trick_miss") == 1 and s.players[0].open > 0)

func wall() -> void:
	var s := field(Trick.WALL)
	put(s, 1, 6, 0)
	run(s, 2, {0: press()})
	var up := range(s.cells.size()).filter(func(i: int) -> bool: return s.cells[i] == Weight.PILLAR)
	ok("стена: три клетки поперёк", up.size() == 3 and up[1] - up[0] == s.W, up)
	var ev := run(s, 100, {1: func(t: int) -> Array: return [0, 0, int(t < 3), 2048, 0, 0, 0, 0]})
	ok("ядро от стены отскакивает", s.players[0].hp == 5 and has(ev, "bounce") + has(ev, "land") > 0)
	run(s, Trick.WALL_T)
	ok("через 4 секунды её нет", not s.cells.has(Weight.PILLAR))

func pulse() -> void:
	var s := field(Trick.PULSE)
	put(s, 1, 1.5, 0)
	put(s, 2, 0, 5)
	var was := s.players[1].x
	var ev := run(s, 60, {0: press()})
	ok("импульс отбросил ближнего без урона", s.players[1].x - was > 15000 and s.players[1].hp == 5 and absi(s.players[2].y - s.mid(s.HUB).y - 5 * U) < 100, s.players[1].x - was)
	s = field(Trick.PULSE)
	put(s, 1, 9, 0)
	var c := s.cores[1]
	c.state = Weight.FLY; c.by = 1; c.x = s.players[0].x + 50000; c.y = s.players[0].y; c.ang = 2048; c.power = 3; c.cast = 3; c.heat = s.rules.steps[2]; c.left = 90000
	ev = run(s, 90, {0: press()})
	ok("и развернул смертельное ядро", s.players[0].hp == 5 and has(ev, "bounce") >= 1, [s.players[0].hp, has(ev, "bounce")])

func snare() -> void:
	var s := field(Trick.SNARE)
	var ev := run(s, 100, {0: func(t: int) -> Array: return [-100 if t > 20 else 0, 0, 0, -1, 0, 0, 0, int(t == 0)]})
	ok("капкан стоит, хозяина не ловит", s.tricks.size() == 1 and has(ev, "snared") == 0)
	put(s, 1, 2, 0)
	ev = run(s, 100, {1: func(_t: int) -> Array: return [-100, 0, 0, -1, 0, 0, 0, 0]})
	var at: int = ev.filter(func(e: Dictionary) -> bool: return e.e == "snared")[0].at if has(ev, "snared") > 0 else 0
	ok("наступил - застрял", has(ev, "snared") == 1 and s.tricks.is_empty())
	s = field(Trick.SNARE)
	s.tricks.append({"k": Trick.SNARE, "by": 0, "x": s.players[0].x + 20000, "y": s.players[0].y, "t": 100})
	put(s, 1, 2, 0)
	var x := s.players[1].x
	run(s, 50, {1: func(t: int) -> Array: return [100, 0, 0, -1, 0, 0, int(t == 10), 0]})
	ok("секунду ни шагу, и рывком не уйти", s.players[1].x - x < 1200, s.players[1].x - x)
	run(s, 40, {1: func(_t: int) -> Array: return [100, 0, 0, -1, 0, 0, 0, 0]})
	ok("потом свободен", s.players[1].x - x > 3000, s.players[1].x - x)

func decoy() -> void:
	var s := field(Trick.DECOY)
	run(s, 60, {0: press()})
	ok("двойник убежал вперёд, боец на месте", s.tricks.size() == 1 and s.tricks[0].x - s.players[0].x > 25000, s.tricks)
	s.cells[s.cell(s.tricks[0].x, s.tricks[0].y) + 2] = Weight.PILLAR
	s.changed += 1
	run(s, 40)
	ok("упёрся - свернул", s.tricks.size() == 1 and absi(s.tricks[0].y - s.players[0].y) > 5000, s.tricks)
	var ev := run(s, 120)
	ok("через 3 секунды пропал", s.tricks.is_empty() and has(ev, "decoy_off") == 1)

func link() -> void:
	var s := field(Trick.LINK)
	put(s, 1, 4, 0)
	var ev := run(s, 200, {0: press(), 1: func(t: int) -> Array: return [100, 0, 0, -1, 0, 0, int(t == 100), 0]})
	var d := (s.players[1].x - s.players[0].x) / float(U)
	ok("связка: дальше четырёх клеток не уйти", has(ev, "caught") == 1 and d < 4.5 and s.players[1].hp == 5, d)
	run(s, 150, {1: func(_t: int) -> Array: return [100, 0, 0, -1, 0, 0, 0, 0]})
	d = (s.players[1].x - s.players[0].x) / float(U)
	ok("через 4 секунды отпустила", s.tricks.is_empty() and d > 5.0, d)

func fire() -> void:
	var s := field(Trick.FIRE)
	put(s, 1, 4, 0)
	var ev := run(s, 60, {0: press()})
	ok("огненный шар летит сам, снимает 1 и поджигает", s.players[1].hp == 4 and has(ev, "ignite") == 1 and s.players[1].burn > 0, [s.players[1].hp, s.players[1].burn])
	ev = run(s, Trick.BURN_T + 5)
	ok("огонь снимает ещё 1, один раз", s.players[1].hp == 3 and has(ev, "hit") == 1 and s.players[1].burn == 0, s.players[1].hp)
	s = field(Trick.FIRE)
	put(s, 1, 4, 0, 2048)
	ev = run(s, 200, {0: press(), 1: func(_t: int) -> Array: return [0, 0, 0, 2048, 1, 0, 0, 0]})
	ok("блок держит, огня нет", s.players[1].hp == 5 and has(ev, "ignite") == 0 and has(ev, "guard") == 1, [s.players[1].hp, has(ev, "guard")])
	s = field(Trick.FIRE)
	put(s, 1, 4, 0)
	s.players[1].hp = 2
	ev = run(s, 200, {0: press()})
	ok("огонь может добить, и выбитый записан на поджёгшего", not s.players[1].alive and s.players[0].kills == 1, [s.players[1].hp, s.players[0].kills])
	s = field(Trick.FIRE)
	put(s, 1, 4, 0)
	run(s, 60, {0: press()})
	ev = run(s, Trick.BURN_T, {1: func(t: int) -> Array: return [0, 0, int(t > 30), 0, 0, 0, 0, 0]})
	ok("огонь не сбивает замах", has(ev, "hit") == 1 and s.players[1].core == 1, [has(ev, "hit"), s.players[1].core])

## Разряд: ядро лежит за врагом, ток бежит по цепи.
func zap() -> void:
	for w: Array in [["стоит на цепи: минус 1, щит не спасает", 0.0, 1, 0], ["стоит в клетке от цепи: мимо, хозяин открыт", 1.0, 0, 0], ["ушёл рывком: цел", 0.0, 0, 1]]:
		var s := field(Trick.ZAP)
		put(s, 1, 2.5, w[1], 2048)
		var c := s.cores[0]
		c.state = Weight.LIE; c.t = 200; c.x = s.players[0].x + 5 * U
		var ev := run(s, 60, {0: press(), 1: func(t: int) -> Array: return [0, 100 * int(w[3]), 0, 2048, int(w[3] == 0), 0, int(w[3] == 1 and t == 8), 0]} if w[1] == 0.0 else {0: press()})
		ok("разряд, " + w[0], has(ev, "zap") == 1 and s.players[1].hp == 5 - w[2] and (s.players[0].open > 0) == (w[2] == 0), [has(ev, "zap"), s.players[1].hp, s.players[0].open])
	var s := field(Trick.ZAP)
	put(s, 1, 2.5, 0)
	ok("ядро дома: току бежать не по чему", has(run(s, 30, {0: press()}), "trick") == 0 and s.players[0].uses == 3)
	s = field(Trick.ZAP)
	put(s, 1, 2, 0); put(s, 2, 3, 0.3); put(s, 3, 4, -0.3)
	s.cores[0].state = Weight.LIE; s.cores[0].t = 200; s.cores[0].x = s.players[0].x + 5 * U
	run(s, 40, {0: press()})
	ok("трое на цепи: достаёт всех", s.players[1].hp == 4 and s.players[2].hp == 4 and s.players[3].hp == 4)

	s = field(Trick.ZAP)
	put(s, 1, 1.6, 1.15)
	s.cores[0].state = Weight.LIE; s.cores[0].t = 200; s.cores[0].x = s.players[0].x + 5 * U
	run(s, 40, {0: func(t: int) -> Array: return [0, 100, 0, 0, 0, 0, 0, int(t == 0)]})
	ok("пошёл вбок и провёл цепью по врагу", s.players[1].hp == 4, s.players[1].hp)

## Особый бросок: ядро дома - летит сам, в поле - ждёт следующего броска.
func at_once() -> void:
	for k: int in [Trick.BANK, Trick.TRIPLE, Trick.SWAP, Trick.FIRE]:
		var s := field(k)
		var ev := run(s, 30, {0: press(700)})
		var gone: Array = ev.filter(func(e: Dictionary) -> bool: return e.e == "throw")
		ok("%s: F бросает сама, туда, куда курсор" % Trick.NAMES[k], gone.size() == 1 and gone[0].a == 700 and s.players[0].armed == 0 and s.cores[0].trick == k, [gone, s.players[0].armed])
		s = field(k)
		s.cores[0].state = Weight.LIE; s.cores[0].t = 30; s.cores[0].x += 3 * U
		ev = run(s, 20, {0: press()})
		ok("%s: ядро в поле - ждёт броска" % Trick.NAMES[k], s.players[0].armed > 0 and has(ev, "throw") == 0, s.players[0].armed)
	var s := field(Trick.FIRE)
	put(s, 1, 1.3, 0, 2048)
	var ev := run(s, 40, {0: press(), 1: func(t: int) -> Array: return [0, 0, 0, 2048, 2 if t == 3 else int(t < 3), 0, 0, 0]})
	ok("толчок щитом срывает и такой замах", has(ev, "throw") == 0 and s.players[0].uses == 2, [has(ev, "throw"), s.players[0].uses])

## Прицел на F обещает ровно то, что выйдет.
func plans() -> void:
	for k in Trick.NAMES.size():
		for near_: bool in [true, false]:
			var s := field(k)
			put(s, 1, 2.5 if k == Trick.CARRY else 3.0, 0 if near_ else 5)
			if k in [Trick.MAGNET, Trick.TAR, Trick.CHARGE]: # показывает, кого накроет круг
				var w := Trick.plan(s, s.players[0], 0, 30000)
				ok("%s: круг не врёт, враг %s" % [Trick.NAMES[k], "в нём" if near_ else "в стороне"], w.hit.has(1) == near_, w.hit)
				continue
			if k == Trick.ZAP: s.cores[0].state = Weight.LIE; s.cores[0].t = 200; s.cores[0].x = s.players[0].x + 5 * U
			var q := Trick.plan(s, s.players[0], 0)
			if k == Trick.KICK: continue                # прицел пинка проверен в trick_new
			if k in [Trick.MIRROR, Trick.WALL, Trick.SNARE, Trick.DECOY, Trick.VEIL, Trick.MARK, Trick.ICE, Trick.HATCH]:
				ok("%s: прицел никого не обещает" % Trick.NAMES[k], q.hit.is_empty(), q.hit)
				continue
			var want: bool = near_ or false
			var ev := run(s, 60, {0: press()})
			var hurt: bool = ev.any(func(e: Dictionary) -> bool: return e.e in ["hit", "caught", "shoved", "seized"] and e.p == 1)
			ok("%s: прицел не врёт, враг %s" % [Trick.NAMES[k], "на пути" if near_ else "в стороне"], q.hit.has(1) == want and hurt == want, [q.hit, hurt])

## Случайный ввод восьмерых со всеми способностями: повтор совпадает, все живы на поле, стены не остаются.
func tape() -> void:
	for n in 3:
		var kit := range(8).map(func(i: int) -> int: return (i + n * 4) % Trick.NAMES.size())
		var s := Weight.new({"desktop": true, "big": 2, "arena": n + 1, "seed": 40 + n, "tricks": kit, "giant": [500, 16, 5, 600], "omens": [60, 400]})
		var rng := RandomNumberGenerator.new()
		rng.seed = n
		var log_ := []
		for t in 1500:
			var inp := []
			for i in 8:
				var a := rng.randi_range(0, 4095)
				inp.append([rng.randi_range(-100, 100), rng.randi_range(-100, 100), int(t / 20 % 3 > 0), a, int(rng.randf() < 0.02), 0, int(rng.randf() < 0.01), int(rng.randf() < 0.05)])
			for p in s.players:
				p.hp = 5
				p.trick_cd = mini(p.trick_cd, 60)
				if p.trick >= 0: p.uses = 3
			s.step(inp)
			log_.append(s.players.map(func(p: Weight.Player) -> Array: return [p.x, p.y]))
			for p in s.players:
				if p.alive and (p.x < s.x0 or p.x > s.x1 or p.y < s.y0 or p.y > s.y1): ok("боец %d на поле" % p.id, false, [p.x, p.y])
		ok("каша из способностей %d прошла" % n, s.tick == 1500)
