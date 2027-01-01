extends "res://tests/trick_rules.gd"
## Способности версии 32, ложная способность и приёмы: об стену, подножка, ящик-снаряд.
## godot --headless --fixed-fps 60 -s tests/trick_new.gd -- --fake={} --feed=

## F на такте 0 (и на такте again), угол a, курсор на d полклеток.
func cast(a := 0, d := 15, again := -1, b := -1) -> Callable:
	return func(t: int) -> Array: return [0, 0, 0, a if t < again or b < 0 else b, 0, 0, 0, int(t == 0 or t == again), d]
func one(ev: Array, name_: String) -> Dictionary:
	for e: Dictionary in ev: if e.e == name_: return e
	return {}
func ball(s: Weight, i: int, dx: float, dy: float, a: int, power := 1) -> void:      # чужое ядро уже летит
	var m := s.mid(s.HUB)
	var c := s.cores[i]
	c.x = m.x + int(dx * U); c.y = m.y + int(dy * U); c.state = Weight.FLY; c.by = i; c.ang = a; c.power = power; c.cast = power; c.left = 120000; c.born = s.tick
	c.heat = s.rules.steps[power - 1]

func _run() -> void:
	magnet(); veil(); mark_(); carry(); kick(); tar(); frost(); charge(); hatch(); drill(); lie_(); moves()
	print("ИТОГ: " + ("всё прошло" if bad == 0 else "ошибок %d" % bad))
	quit(mini(bad, 1))

func magnet() -> void:
	var s := field(Trick.MAGNET)
	put(s, 1, 5, 2)
	run(s, 24, {0: cast(0, 15)})
	var was := s.players[1].x
	run(s, 60)
	ok("магнит тянет врага", s.players[1].x < was - 5000, was - s.players[1].x)
	ok("хозяина не тянет", absi(s.players[0].x - s.mid(s.HUB).x) < 10, s.players[0].x - s.mid(s.HUB).x)
	s = field(Trick.MAGNET)
	put(s, 1, 9, 3)
	run(s, 24, {0: cast(0, 15)})
	ball(s, 1, 5.5, 1.5, 2048)
	run(s, 8)
	ok("лёгкое ядро сворачивает к магниту", s.cores[1].ang != 2048 and absi(Weight.turn(s.cores[1].ang - 2048)) < 400, s.cores[1].ang)
	ball(s, 1, 8, 2, 2048, 2)
	run(s, 12)
	ok("сильное летит прямо", s.cores[1].ang == 2048, s.cores[1].ang)
	run(s, Trick.MAGNET_T)
	ok("через три секунды магнит гаснет", s.tricks.is_empty(), s.tricks)

func veil() -> void:
	var s := field(Trick.VEIL)
	put(s, 1, 9, 0)
	run(s, 10, {0: cast()})
	ball(s, 1, 4, 0, 2048, 2)
	var ev := run(s, 30)
	ok("чужое ядро зависло в завесе", has(ev, "hung") == 1 and s.cores[1].hang > 0 and s.cores[1].vx == 0, s.cores[1].hang)
	ok("висящее не бьёт", not s.cores[1].hits())
	ev = run(s, 90)
	ok("и летит дальше, один раз", has(ev, "hung") == 0 and ev.any(func(e: Dictionary) -> bool: return e.e == "hit" and e.p == 0), ev.size())
	s = field(Trick.VEIL)
	put(s, 1, 4, 0)
	run(s, 12, {0: cast()})
	ev = run(s, 70, {0: func(t: int) -> Array: return [0, 0, int(t < 4), 0, 0, 0, 0, 0, 0]})
	ok("своё ядро проходит сквозь завесу", has(ev, "hung") == 0 and has(ev, "hit") == 1, has(ev, "hit"))

func mark_() -> void:
	var s := field(Trick.MARK)
	var from := s.players[0].x
	var go := func(t: int) -> Array: return [100 if t < 60 else 0, 0, 0, 0, 0, 0, 0, int(t == 0 or t == 80), 0]
	var ev := run(s, 84, {0: go})
	ok("метка возвращает назад", has(ev, "recall") == 1 and s.players[0].x == from, s.players[0].x - from)
	ok("и тратит один заряд", s.players[0].uses == int(s.rules.trick_uses) - 1, s.players[0].uses)
	s = field(Trick.MARK)
	run(s, 1, {0: cast()})
	ev = run(s, Trick.MARK_T + 20)
	ok("не вернулся за три секунды: метка гаснет", s.tricks.is_empty() and has(ev, "faded") == 1)

func carry() -> void:
	var s := field(Trick.CARRY)
	put(s, 1, 2.2, 0)
	var ev := run(s, 80, {0: cast()})
	var far := (s.players[1].x - s.mid(s.HUB).x) / float(U)
	ok("захват несёт врага до четырёх клеток", has(ev, "seized") == 1 and far > 5.0 and far < 7.5, far)
	ok("урона нет", has(ev, "hit") == 0)
	s = field(Trick.CARRY)
	put(s, 1, 2.2, 0)
	s.cells[s.HUB + 5] = Weight.PILLAR
	s.changed += 1
	ev = run(s, 50, {0: cast()})
	ok("донёс до колонны: впечатал", has(ev, "pin") == 1 and has(ev, "slam") == 1, [has(ev, "pin"), has(ev, "slam")])
	s = field(Trick.CARRY)
	put(s, 1, 2.2, 0, 2048)
	ev = run(s, 40, {0: cast(), 1: func(_t: int) -> Array: return [0, 0, 0, 2048, 1, 0, 0, 0]})
	ok("щит останавливает", has(ev, "seized") == 0 and has(ev, "guard") == 1 and s.players[0].open > 0, s.players[0].open)
	s = field(Trick.CARRY)
	ev = run(s, 40, {0: cast()})
	ok("никого: открыт", has(ev, "trick_miss") == 1)

func kick() -> void:
	var s := field(Trick.KICK)
	ok("без ядра рядом не нажать", s.cores[0].state == Weight.HOME and not Trick.can(s, s.players[0]))
	put(s, 1, 4, 0)
	var m := s.mid(s.HUB)
	s.cores[1].state = Weight.LIE; s.cores[1].t = 200; s.cores[1].x = m.x + U; s.cores[1].y = m.y
	var q := Trick.plan(s, s.players[0], 0)
	var ev := run(s, 60, {0: cast()})
	ok("пнул врага его же ядром, прицел не врал", q.hit == [1] and one(ev, "hit").get("p") == 1 and one(ev, "hit").get("dmg") == 1, one(ev, "hit"))
	run(s, 200)
	ok("ядро вернулось хозяину", s.cores[1].by == 1 and s.cores[1].state == Weight.HOME, s.cores[1].state)

func tar() -> void:
	var s := field(Trick.TAR)
	put(s, 1, 3, 0)
	run(s, 24, {0: cast(0, 15)})
	var was := s.players[1].y
	run(s, 30, {1: func(_t: int) -> Array: return [0, 100, 0, -1, 0, 0, 0, 0]})
	var slow := s.players[1].y - was
	s.tricks.clear()
	was = s.players[1].y
	run(s, 30, {1: func(_t: int) -> Array: return [0, 100, 0, -1, 0, 0, 0, 0]})
	ok("в смоле вдвое медленнее", slow * 10 < (s.players[1].y - was) * 7, [slow, s.players[1].y - was])
	s = field(Trick.TAR)
	put(s, 1, 3, 0)
	run(s, 24, {0: cast(0, 15)})
	s.tricks.append({"k": Trick.FLAME, "by": 0, "x": s.players[1].x + 9000, "y": s.players[1].y, "seen": 0, "t": 0})
	var ev := run(s, 6)
	ok("от огня смола вспыхивает вся", has(ev, "flame") == 1 and has(ev, "ignite") == 1 and s.players[1].burn > 0, [has(ev, "flame"), has(ev, "ignite")])

func frost() -> void:
	var s := field(Trick.ICE)
	run(s, 14, {0: cast()})
	ok("лёг лёд", s.ice.size() >= 4 and s.ice.has(s.HUB + 3), s.ice.size())
	run(s, Trick.ICE_T)
	ok("и растаял", s.ice.is_empty(), s.ice.size())

func charge() -> void:
	var s := field(Trick.CHARGE)
	put(s, 1, 4, 0)
	var ev := run(s, 120, {0: cast(0, 15)})
	ok("заряд сам не хлопает", has(ev, "clap") == 0)
	s = field(Trick.CHARGE)
	put(s, 1, 4, 0)
	s.cells[s.HUB + 6] = Weight.PILLAR
	s.changed += 1
	ev = run(s, 60, {0: cast(0, 15, 30)})
	ok("второе F: хлопок, враг у колонны впечатан", has(ev, "clap") == 1 and has(ev, "shoved") == 1 and has(ev, "pin") == 1 and has(ev, "hit") == 0, [has(ev, "clap"), has(ev, "pin")])

func hatch() -> void:
	var s := field(Trick.HATCH)
	run(s, 60, {0: cast(1024, 10, 30, 0)})
	ok("два люка связаны", s.tricks.size() == 1 and s.tricks[0].has("x2"), s.tricks)
	var q: Dictionary = s.tricks[0]
	put(s, 1, (q.x2 - s.mid(s.HUB).x) / float(U) + 3, (q.y2 - s.mid(s.HUB).y) / float(U))
	s.cores[0].state = Weight.FLY; s.cores[0].by = 0; s.cores[0].ang = 0; s.cores[0].power = 1; s.cores[0].left = 90000; s.cores[0].born = s.tick; s.cores[0].hop = false
	s.cores[0].x = q.x - 2 * U; s.cores[0].y = q.y
	var way := s.path(s.cores[0].x, s.cores[0].y, 0, 1, 90000)
	ok("дорожка продолжается из второго люка", way.has("then") and absi(int(way.then[0].x) - int(q.x2)) < 10, way.keys())
	var ev := run(s, 60)
	ok("ядро вышло из второго и попало", has(ev, "hop") == 1 and one(ev, "hit").get("p") == 1, [has(ev, "hop"), one(ev, "hit")])
	s.players[0].x = q.x; s.players[0].y = q.y
	run(s, 1)
	ok("боец тоже проходит", s.players[0].x == int(q.x2), s.players[0].x)
	run(s, 20)
	ok("и сразу обратно не падает", absi(s.players[0].x - int(q.x2)) < 2000)

func drill() -> void:
	var s := field(Trick.DRILL)
	put(s, 1, 4, 0)
	s.cells[s.HUB + 2] = Weight.PILLAR
	s.cells[s.HUB + 3] = Weight.CRATE
	s.changed += 1
	var ev := run(s, 60, {0: cast()})
	ok("пробойник достал за колонной и ящиком", one(ev, "hit").get("p") == 1 and one(ev, "hit").get("dmg") == 1, one(ev, "hit"))
	ok("ящик цел", s.cells[s.HUB + 3] == Weight.CRATE)

func lie_() -> void:
	var s := field(Trick.HOOK)
	put(s, 1, 4, 0)
	var ev := run(s, 40, {0: func(t: int) -> Array: return [0, 0, 0, 0, 0, 0, 0, 2 if t == 0 else 0, 0]})
	ok("ложная: знак и замах есть, крюка нет, заряд цел", has(ev, "trick") == 1 and has(ev, "sham") == 1 and has(ev, "trick_go") == 0 and s.players[0].uses == int(s.rules.trick_uses), has(ev, "sham"))
	ok("и три секунды ждать", s.players[0].trick_cd > 120, s.players[0].trick_cd)

func moves() -> void:
	var s := field(Trick.DECOY)
	put(s, 1, 3, 0)
	s.cells[s.HUB + 5] = Weight.PILLAR
	s.changed += 1
	s._hit(s.players[1], 0, 2, "fly", 1000, 0, s.players[1].x, s.players[1].y, 0, 0, 2)
	var ev := run(s, 20)
	ok("сильный удар у колонны впечатывает", has(ev, "pin") == 1 and s.players[1].pinned > 0)
	var hp := s.players[1].hp
	ball(s, 0, 3, 0, 0, 2)
	ev = run(s, 20)
	ok("следом проходит один удар и снимает одно", s.players[1].hp == hp - 1 and s.players[1].safe > 60, [hp, s.players[1].hp])
	s = field(Trick.DECOY)
	put(s, 1, 3, 1)
	s.cores[0].state = Weight.LIE; s.cores[0].t = 200; s.cores[0].x = s.players[0].x + 6 * U
	run(s, 1)
	ev = run(s, 20, {1: func(t: int) -> Array: return [0, -100, 0, -1, 0, 0, int(t == 0), 0]})
	ok("рывок сквозь натянутую цепь: споткнулся", has(ev, "trip") == 1 and s.players[1].open > 0, [has(ev, "trip"), s.players[1].open])
	s = field(Trick.DECOY)
	s.cells[s.HUB + 1] = Weight.CRATE
	s.changed += 1
	put(s, 1, 4, 0)
	ev = run(s, 50, {0: func(t: int) -> Array: return [0, 0, 0, 0, 2 if t == 5 else int(t < 20), 0, 0, 0]})
	ok("толкнул щитом ящик: он сбил врага", has(ev, "sled") == 1 and has(ev, "bashed") == 1, [has(ev, "sled"), has(ev, "bashed")])
