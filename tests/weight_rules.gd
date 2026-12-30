extends SceneTree
## Проверка правил «Противовеса»: godot --headless -s tests/weight_rules.gd
var bad := 0
const STAY := [Weight.NONE, Weight.NONE, Weight.NONE, Weight.NONE]
const HOLD := [[0, 0, 1, -1, 0], Weight.NONE, Weight.NONE, Weight.NONE]

func ok(name: String, yes: bool, info = "") -> void:
	if not yes: bad += 1
	print("  да " if yes else "НЕТ  ", name, "" if yes else "  <- %s" % [info])

## Пустое поле: бойцы по углам, без ящиков и подвоза.
func clear(change := {}) -> Weight:
	return Weight.new(change.merged({"items": false, "blocks": false, "chest": 0, "duel": false, "gate": 0}))

func put(s: Weight, i: int, x: float, y: float) -> void:
	s.players[i].x = int(x * 10000); s.players[i].y = int(y * 10000)
	s.cores[i].x = s.players[i].x + 4000; s.cores[i].y = s.players[i].y

func shot(s: Weight, i: int, x: float, y: float, power: int) -> Weight.Core:      # чужое ядро уже летит влево
	var c := s.cores[i]
	c.x = int(x * 10000); c.y = int(y * 10000); c.ang = Weight.N / 2; c.power = power; c.heat = s.rules.steps[power - 1]
	c.state = Weight.FLY; c.left = 90000; c.by = i; c.bounces = 0
	s._speed(c, s.rules.fly[power - 1])
	return c

func _brings(n: int) -> bool:                      # приходит ли с подвозом котёл
	var z := Weight.new({"seed": n, "arena": 3, "chest": 0, "duel": false})
	for t in 70 * 60:
		z.step(STAY)
		if z.cells.has(Weight.BOILER): return true
	return false

func throwing(held: int, a: int) -> Array: return [[0, 0, held, a, 0], Weight.NONE, Weight.NONE, Weight.NONE]

func run(s: Weight, n: int, inp := STAY) -> Array:
	var all := []
	for t in n:
		s.step(inp)
		all += s.events.duplicate()
	return all

func has(ev: Array, e: String) -> int: return ev.filter(func(v): return v.e == e).size()
func block(s: Weight, x: int, y: int, k: int) -> int:
	s.cells[y * 15 + x] = k
	return y * 15 + x

func _init() -> void:
	var worst := 0.0
	for i in 720:
		var a := i * TAU / 720
		worst = maxf(worst, absf(angle_difference(Weight.angle(int(cos(a) * 1e6), int(sin(a) * 1e6)) * TAU / Weight.N, a)))
	ok("угол по таблице точнее 0,1 градуса", worst < deg_to_rad(0.1), rad_to_deg(worst))

	# раскрутка: сила 1, 2, 3
	var s := clear()
	put(s, 0, 7.5, 4.5)
	var c := s.cores[0]
	run(s, 30, HOLD)
	ok("зажал - ядро в руках, сила 1", c.state == Weight.HOLD and s.level(c.heat) == 1, [c.state, c.heat])
	run(s, 31, HOLD)
	ok("через секунду сила 2", s.level(c.heat) == 2, c.heat)
	run(s, 118, HOLD)
	ok("до трёх секунд ещё не 3", s.level(c.heat) == 2, c.heat)
	run(s, 3, HOLD)
	ok("через три секунды сила 3", s.level(c.heat) == 3, c.heat)
	ok("передержал - срывается само", has(run(s, s.rules.over + 5, HOLD), "throw") == 1)

	s = clear()
	put(s, 0, 7.5, 4.5)
	s.step(HOLD)
	var wound := 0
	while s.cores[0].state == Weight.HOLD and wound < 60:
		s.step(STAY)
		wound += 1
	ok("короткое касание: сначала замах 0,2 с, потом бросок", wound >= 10 and wound <= 13, wound)

	# бросок в любую сторону летит ровно по показанной полосе
	var off := 0.0
	var ends := 0.0
	var forward := true
	for deg in range(0, 360, 15):
		for held: int in [14, 70, 190]:
			s = clear({"seed": deg})
			put(s, 0, 7.5, 4.5)
			for q in [[9, 4], [5, 3]]: block(s, q[0], q[1], Weight.PILLAR)
			for q in [[7, 6], [7, 7], [4, 6], [10, 2]]: block(s, q[0], q[1], Weight.CRATE)
			for i in [1, 2, 3]: s.players[i].alive = false
			c = s.cores[0]
			var a := deg * Weight.N / 360
			run(s, held, throwing(1, a))
			var way: PackedVector2Array = s.path(s.players[0].x, s.players[0].y, a, s.level(c.heat), s.reach(s.players[0])).pts
			s.step(throwing(0, a))
			if c.state != Weight.FLY or c.ang != a: forward = false
			while c.state == Weight.FLY:
				var best := 1e9
				for k in way.size() - 1: best = minf(best, Geometry2D.get_closest_point_to_segment(Vector2(c.x, c.y), way[k], way[k + 1]).distance_to(Vector2(c.x, c.y)))
				off = maxf(off, best)
				s.step(STAY)
			ends = maxf(ends, Vector2(c.x, c.y).distance_to(way[way.size() - 1]))
	ok("отпустил - полетело туда, куда тянул", forward)
	ok("летит ровно по полосе (24 угла, 3 силы)", off < 900, off)
	ok("останавливается там, где показано", ends < 1200, ends)

	s = clear()
	put(s, 0, 7.5, 4.5)
	run(s, 40, HOLD)
	var ev := run(s, 1, throwing(0, Weight.CANCEL))
	ok("вернул палец в середину - бросок отменён", has(ev, "cancel") == 1 and has(ev, "throw") == 0 and s.cores[0].state == Weight.HOME)

	# возврат
	s = clear()
	put(s, 0, 4.5, 4.5)
	c = s.cores[0]
	run(s, 14, throwing(1, 0))
	s.step(throwing(0, 0))
	while c.state == Weight.FLY: s.step(STAY)
	put(s, 1, 6.8, 4.5)
	ev = run(s, 200)
	ok("само катится назад и никого не ранит", has(ev, "hit") == 0 and has(ev, "home") == 1 and c.state == Weight.HOME, [has(ev, "hit"), c.state])
	s = clear()
	put(s, 0, 4.5, 4.5)
	c = s.cores[0]
	run(s, 14, throwing(1, 0))
	s.step(throwing(0, 0))
	while c.state == Weight.FLY: s.step(STAY)
	s.players[1].x = 68000; s.players[1].y = 45000
	s.players[2].x = 60000; s.players[2].y = 46000
	ev = run(s, 2, HOLD) + run(s, 20)
	ok("рывок кнопкой бьёт всех между, по одному делению", ev.filter(func(e): return e.e == "hit" and e.how == "back" and e.dmg == 1).size() == 2, has(ev, "hit"))
	run(s, 40, HOLD)
	ok("держал кнопку к его возвращению - сразу новая раскрутка", c.state == Weight.HOLD, c.state)

	# к ядру
	const LEAP := [[0, 0, 0, -1, 0, 1], Weight.NONE, Weight.NONE, Weight.NONE]
	s = clear()
	put(s, 0, 3.5, 4.5)
	c = s.cores[0]
	run(s, 70, throwing(1, 0))
	s.step(throwing(0, 0))
	run(s, 45)
	put(s, 1, 5.4, 4.6)
	ev = run(s, 1, LEAP)
	ok("«К ядру» в полёте ядра: ждёт, пока упадёт", s.players[0].hook and has(ev, "pull") == 0)
	s.cores[2].state = Weight.LIE
	var gap := 0
	var safe_ := true
	while c.state == Weight.FLY: ev += run(s, 1)
	gap = c.x - s.players[0].x
	for t in 40:
		ev += run(s, 1)
		if s.players[0].pull > 0 and s.players[0].safe == 0: safe_ = false
	ok("цепь принесла к ядру", has(ev, "pull") == 1 and s.players[0].x > 30000 + gap * 7 / 10, [has(ev, "pull"), s.players[0].x, gap])
	ok("в полёте бойца не задеть", safe_)
	ok("встречного сбило с места без урона", has(ev, "bump") == 1 and s.players[1].hp == 3 and Vector2(s.players[1].x - 54000, s.players[1].y - 46000).length() > 5000, [has(ev, "bump"), s.players[1].x, s.players[1].y])
	run(s, 1, HOLD)
	ok("прилетел - раскрутка сразу с силы 2", c.state == Weight.HOLD and s.level(c.heat) == 2, [c.state, c.heat])
	run(s, 14, throwing(1, 2048))
	s.step(throwing(0, 2048))
	ev = run(s, 90, LEAP)
	ok("второй раз подряд нельзя", has(ev, "pull") == 0 and s.players[0].pull_cd > 0)
	s = clear()
	put(s, 0, 3.5, 4.5)
	block(s, 6, 4, Weight.PILLAR)
	c = s.cores[0]; c.state = Weight.LIE; c.t = 90; c.x = 85000; c.y = 45000
	ok("колонна на пути: лететь нельзя", not s.can_pull(s.players[0]))
	s = clear()
	put(s, 0, 3.5, 4.5)
	c = s.cores[0]; c.state = Weight.LIE; c.t = 90; c.x = 85000; c.y = 45000
	ev = run(s, 1, HOLD)
	ok("кнопка броска, пока ядро лежит, рвёт его сразу", has(ev, "back") == 1 and has(run(s, 60, HOLD), "pull") == 0)

	# быстрый тап
	s = clear()
	put(s, 0, 3.5, 4.5); put(s, 1, 6.5, 6.5); put(s, 2, 3.5, 0.6)
	s.players[0].face = 2048
	run(s, 3, HOLD)
	ev = run(s, 12)
	ok("тап бросает в ближайшего, хотя смотрел в другую сторону", ev.any(func(e): return e.e == "throw" and absi(Weight.turn(e.a - Weight.angle(30000, 20000))) < 30), ev.filter(func(e): return e.e == "throw"))
	s = clear()
	put(s, 0, 3.5, 4.5); put(s, 1, 6.5, 4.5)
	block(s, 5, 4, Weight.PILLAR)
	s.players[0].face = 3072
	run(s, 3, HOLD)
	ev = run(s, 12)
	ok("за колонной не видит: бросает куда смотришь", ev.any(func(e): return e.e == "throw" and e.a == 3072), ev.filter(func(e): return e.e == "throw"))
	s = clear()
	put(s, 0, 3.5, 4.5)
	block(s, 3, 2, Weight.CRATE)
	s.players[0].face = 3072 + 300
	run(s, 3, HOLD)
	ev = run(s, 12)
	ok("врага нет - ровно в ящик по ходу", ev.any(func(e): return e.e == "throw" and e.a == 3072), ev.filter(func(e): return e.e == "throw"))
	s = clear()
	put(s, 0, 3.5, 4.5); put(s, 1, 6.5, 4.5)
	run(s, 14, HOLD)
	ev = run(s, 20)
	ok("подержал, не потянул и отпустил - ядро никуда не улетает", has(ev, "throw") == 0 and has(ev, "cancel") == 1 and s.cores[0].state == Weight.HOME)
	s = clear()
	put(s, 0, 3.5, 4.5); put(s, 1, 6.5, 6.5)
	c = s.cores[0]; c.state = Weight.LIE; c.t = 90; c.x = 60000; c.y = 45000
	ev = []
	while c.state != Weight.HOLD: ev += run(s, 1, HOLD)
	ev += run(s, 20)
	ok("вернул ядро рывком и отпустил кнопку - случайного броска нет", has(ev, "throw") == 0 and c.state == Weight.HOME, has(ev, "throw"))
	var fled := 0
	for v in [310, -310]:                              # тап без упреждения: бегущий поперёк в трёх клетках уходит
		s = clear()
		put(s, 0, 3.5, 4.5); put(s, 1, 6.8, 4.5)
		var side := [[0, 0, 1, -1, 0], [0, 100 if v > 0 else -100, 0, -1, 0], Weight.NONE, Weight.NONE]
		run(s, 3, side)
		side[0] = Weight.NONE
		run(s, 80, side)
		fled += int(s.players[1].hp == 3)
	ok("тап не попадает в бегущего поперёк с трёх клеток", fled == 2, fled)

	# урон: сколько силы, столько и здоровья
	for q in [1, 2, 3]:
		s = clear()
		put(s, 0, 7.5, 4.5); put(s, 1, 1, 8)
		shot(s, 1, 11.5, 4.5, q)
		run(s, 80)
		ok("сила %d снимает %d" % [q, q], s.players[0].hp == 3 - q, s.players[0].hp)
	ok("сила 3 - насмерть", not s.players[0].alive)
	s = clear()
	put(s, 0, 7.5, 4.5); put(s, 1, 1, 8)
	s.players[0].shield = true
	shot(s, 1, 11.5, 4.5, 3)
	ev = run(s, 80)
	ok("щит держит даже смертельный удар и пропадает", has(ev, "block") == 1 and s.players[0].hp == 3 and not s.players[0].shield)
	s = clear()
	put(s, 0, 7.5, 4.5); put(s, 1, 1, 8)
	shot(s, 0, 11.5, 4.5, 2)
	run(s, 60)
	ok("своё ядро не ранит", s.players[0].hp == 3)

	# от броска с четырёх клеток можно уйти шагом вбок, даже заметив его через 0,3 с
	for q in [1, 2, 3]:
		s = clear()
		put(s, 0, 7.5, 4.5); put(s, 1, 1, 8)
		shot(s, 1, 11.5, 4.5, q)
		run(s, 18)
		run(s, 60, [[0, 100, 0, -1, 0], Weight.NONE, Weight.NONE, Weight.NONE])
		ok("бросок силы %d с 4 клеток успеваешь обойти" % q, s.players[0].hp == 3, s.players[0].hp)

	# отбор
	var marks_ := {}
	for from in range(0, 50):                       # на каком тике нажал - тем и закончилось
		s = clear()
		put(s, 0, 7.5, 4.5); put(s, 1, 1, 8)
		s.players[0].face = 0
		c = shot(s, 1, 11.0, 4.5, 2)
		ev = run(s, from)
		if s.players[0].hp < 3: break
		ev += run(s, 1, [[0, 0, 0, -1, 1], Weight.NONE, Weight.NONE, Weight.NONE])
		ev += run(s, 12)
		var r := "отбор" if has(ev, "perfect") == 1 else "нет"
		if r == "нет": r = ev.filter(func(e): return e.e == "miss").map(func(e): return e.why)[0] if has(ev, "miss") else "нет"
		marks_[r] = marks_.get(r, 0) + 1
		if r == "отбор" and (c.by != 0 or s.players[0].core != 1 or s.level(c.heat) != 3 or s.players[0].hp != 3): ok("отобранное в руках и на ступень сильнее", false, [c.by, c.heat])
	ok("отбор выходит только в узком окне 6-10 тиков", marks_.get("отбор", 0) >= 6 and marks_.get("отбор", 0) <= 10, marks_)
	print("     (окно отбора, тиков: ", marks_, ")")
	s = clear()                                      # нажал отбор и тут же бросок: своё гаснет, лишних бросков нет
	put(s, 0, 7.5, 4.5); put(s, 1, 1, 8)
	s.players[0].face = 0
	shot(s, 1, 11.0, 4.5, 2)
	for t in 60:
		if s.near(s.players[0], s.cores[1].x, s.cores[1].y, 10200): break
		s.step(STAY)
	ev = run(s, 1, [[0, 0, 0, -1, 1], Weight.NONE, Weight.NONE, Weight.NONE]) + run(s, 8, HOLD)
	var two := s.cores[0].state
	ev += run(s, 400)
	ok("отбор во время своей раскрутки не ломает ядра", has(ev, "perfect") == 1 and two == Weight.HOME and has(ev, "throw") == 1 and s.players[0].core == -1, [has(ev, "perfect"), two, has(ev, "throw"), s.players[0].core])
	s = clear()                                      # руки заняты отобранным: своё вернулось, но в руки не лезет
	put(s, 0, 7.5, 4.5); put(s, 1, 1, 8)
	s._catch(s.players[0], shot(s, 1, 8.0, 4.5, 2))
	s._hold(s.players[0], s.cores[0])
	ok("в руках всегда одно ядро", s.players[0].core == 1 and s.cores[0].state == Weight.HOME and s.cores[1].state == Weight.HOLD, [s.players[0].core, s.cores[0].state])
	s = clear()
	put(s, 0, 7.5, 4.5); put(s, 1, 1, 8)
	s.players[0].face = Weight.Q
	shot(s, 1, 11.0, 4.5, 1)
	for t in 60:
		if s.near(s.players[0], s.cores[1].x, s.cores[1].y, 9500): break
		s.step(STAY)
	ev = run(s, 20, [[0, 0, 0, -1, 1], Weight.NONE, Weight.NONE, Weight.NONE])
	ok("боком не отобрать, и видно почему", has(ev, "perfect") == 0 and s.players[0].hp == 2 and ev.any(func(e): return e.e == "miss" and e.why == "side"), [has(ev, "perfect"), s.players[0].hp])
	s = clear()
	put(s, 0, 7.5, 4.5)
	ev = run(s, 1, [[0, 0, 0, -1, 1], Weight.NONE, Weight.NONE, Weight.NONE])
	ev += run(s, 6)
	var slow := s.players[0].x
	run(s, 10, [[100, 0, 1, 0, 1], Weight.NONE, Weight.NONE, Weight.NONE])
	ok("промахнулся - стоишь открытый и бросить не можешь", has(ev, "miss") == 1 and s.players[0].core == -1 and s.players[0].x - slow < 2500, [s.players[0].core, s.players[0].x - slow])
	s = clear()
	put(s, 0, 7.5, 4.5); put(s, 1, 1, 8)
	s._catch(s.players[0], shot(s, 1, 8.2, 4.5, 1))
	run(s, 14, throwing(1, 0))
	ev = run(s, 1, throwing(0, 0))
	ok("отобранное бросаешь сам, силой 2", has(ev, "throw") == 1 and ev.filter(func(e): return e.e == "throw")[0].power == 2)
	c = s.cores[1]
	while c.state == Weight.FLY: s.step(STAY)
	ok("после броска оно возвращается хозяину", c.by == 1 and c.state == Weight.LIE, [c.by, c.state])
	s = clear()
	put(s, 0, 7.5, 4.5); put(s, 1, 1, 8)
	s._catch(s.players[0], shot(s, 1, 8.2, 4.5, 1))
	ok("отобранное нельзя держать вечно", has(run(s, s.rules.keep + 2), "throw") == 1)

	# ядро в ядро
	s = clear()
	put(s, 0, 2, 4.5); put(s, 1, 13, 4.5)
	# равные отлетают, сильное сбивает слабое и летит дальше, став на ступень слабее
	var meet := func(mine: int, his: int) -> Array:
		var z := clear()
		put(z, 0, 2, 4.5); put(z, 1, 13, 4.5)
		shot(z, 0, 6, 4.5, mine); z.cores[0].ang = 0; z._speed(z.cores[0], z.rules.fly[mine - 1])
		shot(z, 1, 7.2, 4.5, his)
		var got := []
		while got.is_empty() and z.tick < 30: got = run(z, 1).filter(func(e): return e.e == "clash")
		var a := z.cores[0]
		var b := z.cores[1]
		return [got.size(), got[0].win if got.size() else -9, a.power if a.state == Weight.FLY else 0, b.power if b.state == Weight.FLY else 0, a.warm + b.warm, z.players[0].hp + z.players[1].hp]
	var table := []
	for q in [[1, 1], [2, 2], [2, 1], [3, 1], [3, 2], [1, 3], [2, 3]]: table.append(meet.call(q[0], q[1]))
	ok("равные отлетают, сильное пробивает слабое и слабеет на ступень, усиления никому", table == [[1, -1, 0, 0, 0, 6], [1, -1, 0, 0, 0, 6], [1, 0, 1, 0, 0, 6], [1, 0, 2, 0, 0, 6], [1, 0, 2, 0, 0, 6], [1, 1, 0, 2, 0, 6], [1, 1, 0, 2, 0, 6]], table)
	s = clear()
	put(s, 0, 2, 4.5); put(s, 1, 13, 4.5)
	shot(s, 0, 6, 4.5, 3); s.cores[0].ang = 0; s._speed(s.cores[0], 540)
	shot(s, 1, 7.2, 4.5, 3)
	ev = run(s, 10)
	ok("третья в третью - взрыв, никого не ранит", has(ev, "boom") == 1 and s.players[0].hp == 3 and s.players[1].hp == 3, [has(ev, "boom")])
	s = clear()
	put(s, 0, 4, 4.5); put(s, 1, 9, 4.5)
	shot(s, 0, 4.3, 4.5, 1); s.cores[0].ang = 0; s._speed(s.cores[0], 380)
	shot(s, 1, 6, 4.5, 3)
	ev = run(s, 40)
	ok("пробившее слабое ядро добивает силой 2", s.players[0].hp == 1 and has(ev, "clash") == 1, [s.players[0].hp, has(ev, "clash")])
	# подсказка на кнопке не врёт: «Сбей!» - тап спасёт, «Уйди!» - тап не спасёт
	var fibs := []
	var said := {1: 0, 0: 0, -1: 0}
	for power in [1, 2, 3]:
		for step in 46:
			for tilt in [0, 60]:
				var z := clear()
				put(z, 0, 3.5, 4.5); put(z, 1, 13, 4.5); put(z, 2, 1, 8.5); put(z, 3, 14, 8.5)
				var u := shot(z, 1, 4.3 + step * 0.1, 4.5, power)
				if tilt: u.ang = Weight.angle(z.players[0].x - u.x, z.players[0].y + 2500 - u.y)      # летит не точно в середину
				z._speed(u, z.rules.fly[power - 1])
				var may := z.answer(z.players[0])
				said[may] += 1
				if may == 0: continue
				var got := run(z, 4, [[0, 0, 1, -1, 0, 0], Weight.NONE, Weight.NONE, Weight.NONE])
				got.append_array(run(z, 70))
				if (has(got, "hit") > 0) != (may < 0): fibs.append([power, step, tilt, may, has(got, "hit"), has(got, "clash")])
	ok("«Сбей!» - тап спасёт, «Уйди!» - не спасёт: %d проверок" % (said[1] + said[-1]), said[1] > 25 and said[-1] > 25 and fibs.size() <= 4, [said, fibs.size(), fibs.slice(0, 14)])

	# рывок
	s = clear()
	put(s, 0, 3.5, 4.5); put(s, 1, 13, 4.5)
	run(s, 14, [[0, 100, 0, -1, 0, 0, 1], Weight.NONE, Weight.NONE, Weight.NONE])
	ok("рывок переносит чуть дальше двух клеток и остывает", absi(s.players[0].y - 45000 - 22900) < 2500 + 14 * 520 and s.players[0].y > 65000 and s.players[0].dash == 0 and s.players[0].dash_cd > 180, [s.players[0].y, s.players[0].dash_cd])
	var missed := []
	for lag in range(0, 40, 2):                        # ядро летит, рывок вдоль него: сквозь или попадание
		s = clear()
		put(s, 0, 3.5, 4.5); put(s, 1, 13, 4.5)
		shot(s, 1, 9, 4.5, 3)
		run(s, lag)
		ev = run(s, 1, [[100, 0, 0, -1, 0, 0, 1], Weight.NONE, Weight.NONE, Weight.NONE]) + run(s, 60)
		missed.append([has(ev, "dodge"), has(ev, "hit")])
	ok("вовремя - ядро проходит сквозь, рано или поздно - попадает", missed.has([1, 0]) and missed.has([0, 1]) and not missed.has([1, 1]), missed)
	s = clear()
	put(s, 0, 4.5, 4.5); put(s, 1, 6.5, 4.5); put(s, 2, 1, 8.5); put(s, 3, 14, 8.5)
	run(s, 14, [[100, 0, 0, -1, 0, 0, 1], Weight.NONE, Weight.NONE, Weight.NONE])
	ok("без перековки рывок никого не бьёт и проходит насквозь", s.players[1].hp == 3 and s.players[0].x > s.players[1].x - 10000, [s.players[1].hp, s.players[0].x, s.players[1].x])
	s = clear()
	put(s, 0, 4.5, 4.5); put(s, 1, 13, 8)
	block(s, 5, 4, Weight.CRATE)
	run(s, 14, [[100, 0, 0, -1, 0, 0, 1], Weight.NONE, Weight.NONE, Weight.NONE])
	ok("ящик рывку не пройти", s.cells[4 * 15 + 5] == Weight.CRATE and s.players[0].x < 50000, s.players[0].x)
	s = clear()
	put(s, 0, 0.5, 4.5)
	run(s, 14, [[-100, 0, 0, -1, 0, 0, 1], Weight.NONE, Weight.NONE, Weight.NONE])
	ok("рывок не выносит за борт", s.players[0].x >= Weight.BR, s.players[0].x)

	# расплата за промах полным броском
	var miss := func(rules := {}, power := 3, foe_x := 13.5) -> Weight:
		var z := clear(rules)
		put(z, 0, 3.5, 4.5); put(z, 1, foe_x, 4.5); put(z, 2, 1, 8.5); put(z, 3, 14, 8.5)
		run(z, [0, 14, 70, 190][power], throwing(1, 0))
		z.step(throwing(0, 0))
		while z.cores[0].state == Weight.FLY: z.step(STAY)
		return z
	s = miss.call()
	ok("полный бросок в пустоту: ядро застряло, цепь держит", s.players[0].tied > 50 and s.cores[0].stuck > 50 and s.players[0].whiffs == 1, [s.players[0].tied, s.cores[0].stuck])
	var x0 := s.players[0].x
	run(s, 20, [[-100, 0, 0, -1, 0], Weight.NONE, Weight.NONE, Weight.NONE])
	ok("на цепи еле идёт", x0 - s.players[0].x > 1000 and x0 - s.players[0].x < 7000, x0 - s.players[0].x)
	var pair := []
	for tied in [0, 40]:
		s = clear(); put(s, 0, 4.5, 4.5); put(s, 1, 12, 8)
		s.players[0].tied = tied
		s._hit(s.players[0], 1, 1, "fly", 1000, 0, 45000, 45000)
		pair.append([s.players[0].hp, s.players[0].tied])
	ok("удар по пойманному сильнее на 1 и освобождает его", pair == [[2, 0], [1, 0]], pair)
	s = miss.call()
	run(s, int(s.rules.whiff) + 2)
	ok("через секунду цепь отпускает", s.players[0].tied == 0)
	s = miss.call()
	ev = run(s, 2, [[0, 0, 0, -1, 0, 1], Weight.NONE, Weight.NONE, Weight.NONE])
	ok("«К ядру» вырывает сразу", s.players[0].tied == 0 and has(ev, "pull") == 1, [s.players[0].tied, has(ev, "pull")])
	ok("силой 1 и 2 промах прощается", miss.call({}, 1).players[0].tied == 0 and miss.call({}, 2).players[0].tied == 0)
	ok("попал - расплаты нет", miss.call({}, 3, 7.0).players[0].tied == 0)
	s = clear(); put(s, 0, 3.5, 4.5); put(s, 1, 14, 8.5); put(s, 2, 1, 8.5); put(s, 3, 14, 0.5)
	block(s, 7, 4, Weight.CRATE)
	run(s, 190, throwing(1, 0))
	run(s, 60, throwing(0, 0))
	ok("сломал ящик - тоже не промах", s.players[0].whiffs == 0 and s.cells[4 * 15 + 7] == Weight.FREE)

	# перековка
	s = clear(); put(s, 0, 4.5, 4.5); put(s, 1, 14, 8)
	for k in [Weight.HEAT, Weight.HEAT, Weight.HEAT, Weight.CHAIN, Weight.CHAIN, Weight.CHAIN, Weight.SPEED]:
		if s.wants(s.players[0], k): s.items = [{"x": 45000, "y": 45000, "kind": k, "t": 0}]
		run(s, 2)
	ok("первое усиление до 3 перековано, остальные не выше 2", s.players[0].forge == Weight.HEAT and s.players[0].up == [1, 3, 2] and not s.wants(s.players[0], Weight.CHAIN), [s.players[0].forge, s.players[0].up])
	ok("перековки хватает на три применения", s.players[0].charge == 3, s.players[0].charge)
	s = clear(); put(s, 0, 2.5, 4.5); put(s, 1, 5.3, 4.5); put(s, 2, 14, 8.5); put(s, 3, 14, 0.5)
	s.players[0].up = [3, 0, 0]; s.players[0].forge = Weight.SPEED; s.players[0].charge = 3
	block(s, 3, 4, Weight.CRATE); block(s, 4, 4, Weight.IRON)
	ev = run(s, 14, [[100, 0, 0, -1, 0, 0, 1], Weight.NONE, Weight.NONE, Weight.NONE])
	ok("Таран: рывок ломает ящики и бьёт встречного на 1, один раз", s.cells[4 * 15 + 3] == Weight.FREE and s.cells[4 * 15 + 4] == Weight.FREE and s.players[1].hp == 2 and s.players[0].charge == 2, [s.cells[4 * 15 + 3], s.cells[4 * 15 + 4], s.players[1].hp, s.players[0].charge, s.players[0].x])
	for k in 2:
		s.players[0].dash_cd = 0
		ev = run(s, 14, [[-100, 0, 0, -1, 0, 0, 1], Weight.NONE, Weight.NONE, Weight.NONE])
	ok("после трёх рывков Таран кончился, ход остался на второй ступени", s.players[0].forge == -1 and s.players[0].up == [2, 0, 0] and has(ev, "spent") == 1 and s.wants(s.players[0], Weight.SPEED), [s.players[0].forge, s.players[0].up])
	s.items = [{"x": s.players[0].x, "y": s.players[0].y, "kind": Weight.SPEED, "t": 0}]
	run(s, 2)
	ok("собрал ещё одно - перековка вернулась", s.players[0].forge == Weight.SPEED and s.players[0].charge == 3)
	var spent := []                                     # тап перековку не тратит, сильный бросок тратит
	for power in 3:
		s = clear(); put(s, 0, 7.5, 4.5); put(s, 1, 14, 8.5); put(s, 2, 1, 8.5); put(s, 3, 14, 0.5)
		s.players[0].up = [0, 3, 0]; s.players[0].forge = Weight.HEAT; s.players[0].charge = 3
		while s.cores[0].state != Weight.HOLD or s.cores[0].wound < s.rules.wind + 1 or s.level(s.cores[0].heat) < power + 1: s.step(throwing(1, 0))
		s.step(throwing(0, 0))
		spent.append([s.cores[0].power, s.players[0].charge])
	ok("слабый бросок перековку не тратит, сильный тратит одно применение", spent == [[1, 3], [2, 2], [3, 2]], spent)
	var turns := []
	for forge in [-1, Weight.CHAIN]:
		s = clear({"range": [90000, 90000, 90000, 90000]}); put(s, 0, 6.5, 4.5); put(s, 1, 14, 8.5); put(s, 2, 1, 8.5); put(s, 3, 14, 0.5)
		block(s, 5, 4, Weight.PILLAR); block(s, 8, 4, Weight.PILLAR)
		s.players[0].forge = forge
		c = shot(s, 0, 7.2, 4.5, 2); c.ang = 0; s._speed(c, 380); c.trait_ = s.mark(s.players[0], 2)
		s.players[0].y = 80000
		turns.append(has(run(s, 60), "bounce"))
	ok("Рикошет: на один отскок больше", turns[1] == turns[0] + 1, turns)
	var lies := []                                  # полоса и круг не врут ни с одной перековкой: место, ящики, кого заденет
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 5
	for n in 240:
		s = clear({"seed": n})
		put(s, 0, 7.5, 4.5); put(s, 1, 4.5 + rnd.randf() * 6, 1.5); put(s, 2, 1, 8.5); put(s, 3, 14, 8.5)
		for i in s.cells.size():
			var there := Weight.mid(i)
			if rnd.randf() < 0.25 and maxi(absi(there.x - 75000), absi(there.y - 45000)) > 9000 and not s.near(s.players[1], there.x, there.y, 11000): s.cells[i] = [Weight.CRATE, Weight.IRON, Weight.PILLAR][rnd.randi() % 3]
		var a := rnd.randi() % Weight.N
		var me := s.players[0]
		me.forge = n % 3
		me.up[me.forge] = 3
		me.charge = 3
		var held: int = [14, 40, 100][rnd.randi() % 3]
		run(s, held, throwing(1, a))
		c = s.cores[0]
		var power := s.level(c.heat)
		var plan := s.lane(me, a, power)
		var end: Vector2 = plan.pts[plan.pts.size() - 1]
		s.step(throwing(0, a))
		me.y = 45000
		var boom := Vector2(-1, -1)
		while c.state == Weight.FLY:
			s.step(STAY)
			for e in s.events: if e.e == "burst": boom = Vector2(e.x, e.y)
			if s.events.any(func(e): return e.e == "hit"): break
		if s.events.any(func(e): return e.e == "hit" and e.how == "fly"): continue      # остановилось раньше: попало
		if absf(end.x - c.x) + absf(end.y - c.y) > 1800: lies.append([n, "место", end, c.x, c.y])
		if (boom.x >= 0) != (n % 3 == Weight.HEAT and power > 1): lies.append([n, "взрыв", boom, power])
		if boom.x >= 0 and boom.distance_to(end) > 1800: lies.append([n, "круг", boom, end])
		if boom.x >= 0 and (s.players[1].hp < 3) != s.near(s.players[1], int(boom.x), int(boom.y), int(s.rules.burst) + Weight.PR / 2) and s.players[1].kx == 0: lies.append([n, "урон", s.players[1].hp])
		if s.players[0].hp < 3: lies.append([n, "задел себя"])
	ok("полоса прицела и круг взрыва не врут с любой перековкой (240 бросков)", lies.is_empty(), [lies.size(), lies.slice(0, 4)])
	s = clear({"god": 0}); put(s, 0, 4.5, 4.5); put(s, 1, 12, 8)
	s._hit(s.players[0], 1, 3, "fly", 1000, 0, 45000, 45000)
	s._hit(s.players[0], 1, 3, "fly", 1000, 0, 45000, 45000)
	ok("мастерская: бессмертный не выбывает", s.players[0].alive and s.players[0].hp == 1, s.players[0].hp)

	# усиления чувствуются
	var ran := []
	for up in [0, 3]:
		s = clear(); put(s, 0, 2, 4.5); s.players[0].up = [up, up, up]
		run(s, 60, [[100, 0, 0, -1, 0], Weight.NONE, Weight.NONE, Weight.NONE])
		var ticks := 0
		var z := clear(); put(z, 0, 2, 4.5); z.players[0].up = [up, up, up]
		while (z.players[0].core < 0 or z.level(z.cores[0].heat) < 2) and ticks < 200:
			z.step(throwing(1, 0)); ticks += 1
		ran.append([s.players[0].x, ticks, z.reach(z.players[0])])
	ok("полный набор: ход +39%%, раскрутка вдвое быстрее, бросок дальше на пятую часть", absf((ran[1][0] - 20000) / float(ran[0][0] - 20000) - 1.39) < 0.03 and ran[1][1] * 2 <= ran[0][1] + 3 and absi(ran[1][2] * 100 / ran[0][2] - 121) < 3, ran)

	# ящики и котлы
	for q in [1, 2, 3]:
		s = clear()
		put(s, 0, 4.5, 4.5); put(s, 1, 14, 8)
		for x in [6, 7, 8, 9]: block(s, x, 4, Weight.CRATE)
		shot(s, 0, 5.0, 4.5, q); s.cores[0].ang = 0; s._speed(s.cores[0], 460)
		ev = run(s, 80)
		ok("сила %d ломает %d" % [q, q], has(ev, "break") == q, has(ev, "break"))
	for q in [[1, Weight.CRATE, 0], [2, Weight.FREE, 1], [3, Weight.FREE, 2]]:
		s = clear()
		put(s, 0, 4.5, 4.5); put(s, 1, 14, 8)
		block(s, 6, 4, Weight.IRON); block(s, 7, 4, Weight.CRATE)
		c = shot(s, 0, 5.0, 4.5, q[0]); c.ang = 0; s._speed(c, 460)
		var way2 := s.path(50000, 45000, 0, q[0], 60000)
		ev = run(s, 60)
		ok("кованый ящик, сила %d" % q[0], s.cells[4 * 15 + 6] == q[1] and has(ev, "break") == q[2] and way2.crates.size() == q[2], [s.cells[4 * 15 + 6], has(ev, "break"), way2.crates])
	s = clear()
	put(s, 0, 4.5, 4.5)
	block(s, 6, 4, Weight.CRATE)
	c = s.cores[0]
	run(s, 14, throwing(1, 0))
	s.step(throwing(0, 0))
	while c.state == Weight.FLY: s.step(STAY)
	ev = run(s, 2, HOLD) + run(s, 20)
	ok("застряло в досках: сразу не вырвать", has(ev, "back") == 0 and c.state == Weight.LIE)
	ev = run(s, 25) + run(s, 2, HOLD) + run(s, 30)
	ok("потом возвращается", c.state == Weight.HOME, c.state)

	# швартовая тумба: отскок не тратится, полная дальность заново, быстрее, и полоса на полу не врёт
	s = clear()
	put(s, 0, 4.5, 4.5)
	put(s, 1, 14.5, 8.5); put(s, 2, 14.5, 0.5); put(s, 3, 0.5, 8.5)
	block(s, 7, 4, Weight.POST)
	block(s, 3, 4, Weight.POST)
	c = s.cores[0]
	run(s, 14, throwing(1, 0))
	var lane: PackedVector2Array = s.path(s.players[0].x, s.players[0].y, 0, 1, s.reach(s.players[0])).pts
	s.players[0].y = 85000                             # бросил и ушёл с дороги
	s.step(throwing(0, 0))
	c.y = 45000
	var was := absi(c.vx)
	var fast := 0
	var springs := 0
	while c.state == Weight.FLY:
		for e in run(s, 1): if e.e == "bounce" and e.post >= 0: springs += 1
		if c.posts > 0 and c.state == Weight.FLY: fast = absi(c.vx)
	ok("тумба пружинит дважды за бросок, третья уже как колонна", springs == 2 and c.bounces == 1, [springs, c.bounces])
	ok("от тумбы ядро летит быстрее", absi(fast - was * s.rules.kick / 100) < 3, [was, fast])
	ok("полоса прицела ведёт туда же и от тумбы", lane.size() == 5 and absi(int(lane[4].x) - c.x) < 400, [lane, c.x])
	s = Weight.new({"seed": 2, "arena": 3})
	s.players[1].alive = false; s.players[2].alive = false
	s._duel()
	run(s, 100)
	ok("в доке восемь тумб, и дуэль их не убирает", s.cells.count(Weight.POST) == 8 and s.cells.count(Weight.CRATE) == 0, s.cells.count(Weight.POST))
	ok("подвоз не приносит в док котлы", not range(8).any(func(n): return _brings(n)))

	# удар ломает: сбитый летит и проламывает собой ящики
	for row: Array in [[1, 0.9, 1], [2, 1.7, 0], [3, 3.0, 0]]:           # сила, сколько клеток, остался ли ящик
		s = clear()
		put(s, 0, 10.5, 4.5); put(s, 1, 14.5, 8.5); put(s, 2, 14.5, 0.5); put(s, 3, 0.5, 8.5)
		if row[0] == 3: s.players[0].hp = 3
		var clean_ := clear()
		put(clean_, 0, 10.5, 4.5); put(clean_, 1, 14.5, 8.5); put(clean_, 2, 14.5, 0.5); put(clean_, 3, 0.5, 8.5)
		block(s, 9, 4, Weight.CRATE)
		for z: Weight in [s, clean_]:
			z._hit(z.players[0], 1, row[0], "fly", -1000, 0, z.players[0].x, z.players[0].y)
		var seen_ := run(s, 60)
		run(clean_, 60)
		var gone_ := (105000 - clean_.players[0].x) / 10000.0
		ok("сила %d отбрасывает на %.1f клетки" % [row[0], [0.9, 2.0, 3.0][row[0] - 1]], absf(gone_ - [0.9, 2.0, 3.0][row[0] - 1]) < 0.25, gone_)
		ok("сила %d: ящик за спиной %s" % [row[0], "цел" if row[2] else "проломлен"], (s.cells[4 * 15 + 9] == Weight.CRATE) == (row[2] == 1) and has(seen_, "break") == 1 - row[2], s.players[0].x)
	s = clear()
	put(s, 0, 10.5, 4.5); put(s, 1, 14.5, 8.5); put(s, 2, 14.5, 0.5); put(s, 3, 0.5, 8.5)
	block(s, 9, 4, Weight.IRON)
	s._hit(s.players[0], 1, 2, "fly", -1000, 0, 105000, 45000)
	var slams := run(s, 40)
	ok("кованый держит: оковы слетели, боец ударился", s.cells[4 * 15 + 9] == Weight.CRATE and has(slams, "slam") == 1 and s.players[0].x >= 103000, [has(slams, "slam"), s.players[0].x])
	s = clear()
	put(s, 0, 10.5, 4.5); put(s, 1, 14.5, 8.5); put(s, 2, 14.5, 0.5); put(s, 3, 0.5, 8.5)
	for x in [9, 8, 7, 6]: block(s, x, 4, Weight.CRATE)
	s._hit(s.players[0], 1, 3, "fly", -1000, 0, 105000, 45000)
	var fall := run(s, 60)
	ok("смертельный проносит тело сквозь ящики, ломает не больше трёх", not s.players[0].alive and has(fall, "break") in [2, 3] and s.players[1].crates == has(fall, "break") and s.cells[4 * 15 + 6] == Weight.CRATE, has(fall, "break"))
	ok("тело долетело ровно один раз, место не изменилось", has(fall, "wreck") == 1 and s.players[0].place == 4)
	s = clear()
	s.players[2].alive = false; s.players[3].alive = false
	put(s, 0, 10.5, 4.5); put(s, 1, 14.5, 8.5)
	s._hit(s.players[0], 1, 3, "fly", -1000, 0, 105000, 45000)
	run(s, 1)
	var flew := 0
	while s.coast(): flew += 1
	ok("последний удар боя тоже видно до конца", s.over and s.winner == 1 and flew > 10 and s.players[0].x < 80000, [flew, s.players[0].x])

	# лёд
	var slip := []
	for icy in 2:
		s = clear({"arena": 4})
		s.ice.clear()
		if icy: for i in s.cells.size(): s.ice[i] = true
		put(s, 0, 2.5, 4.5); put(s, 1, 14.5, 8.5); put(s, 2, 14.5, 0.5); put(s, 3, 0.5, 8.5)
		run(s, 6, [[100, 0, 0, -1, 0], Weight.NONE, Weight.NONE, Weight.NONE])
		var start_ := s.players[0].x - 25000
		run(s, 60, [[100, 0, 0, -1, 0], Weight.NONE, Weight.NONE, Weight.NONE])
		var top_ := s.players[0].vx
		var from_ := s.players[0].x
		run(s, 60)
		slip.append([start_, top_, s.players[0].x - from_])
	ok("по льду разгоняешься дольше, но бежишь быстрее", slip[1][0] < slip[0][0] * 0.6 and slip[1][1] > slip[0][1] * 1.1, slip)
	ok("отпустил стик - скользишь от одной до двух клеток", slip[0][2] == 0 and slip[1][2] > 10000 and slip[1][2] < 20000, slip)
	s = clear({"arena": 4})
	s.ice.clear()
	for i in s.cells.size(): s.ice[i] = true
	put(s, 0, 12.5, 4.5); put(s, 1, 14.5, 8.5); put(s, 2, 14.5, 0.5); put(s, 3, 0.5, 8.5)
	s._hit(s.players[0], 1, 2, "fly", -1000, 0, 125000, 45000)
	run(s, 90)
	ok("по льду сбитый летит вдвое дальше", 125000 - s.players[0].x > 36000 and 125000 - s.players[0].x < 44000, 125000 - s.players[0].x)
	s = Weight.new({"seed": 1, "arena": 4})
	ok("лёд лежит одинаково у всех углов", not s.ice.is_empty() and s.ice.keys().all(func(i): return s.ice.has(134 - i) and s.ice.has(i / 15 * 15 + 14 - i % 15)) and not s.ice.has(0))
	s = clear({"arena": 4})
	s.cells[1 * 15 + 4] = Weight.PILLAR
	put(s, 0, 3.76, 0.65)                          # правым плечом цепляет колонну, под ногами лёд, идёт вниз
	for i in 135: s.ice[i] = true
	run(s, 60, [[0, 100, 0, -1, 0], Weight.NONE, Weight.NONE, Weight.NONE])
	ok("на льду боец обходит угол, а не прилипает", s.players[0].y > 20000, [s.players[0].x, s.players[0].y])
	s = clear()
	put(s, 0, 3, 4.5); put(s, 1, 9, 8)
	run(s, 90, throwing(1, 0))
	shot(s, 1, 4.2, 4.5, 1)
	var struck := run(s, 45, throwing(1, 0)).filter(func(e): return e.e == "hit" and e.p == 0)
	ok("удар выбил ядро, кнопка зажата: раскрутка с начала и прицел тот же", struck.size() == 1 and s.players[0].core == 0 and s.players[0].aim == 0 and s.cores[0].heat < 900, [struck.size(), s.players[0].core, s.cores[0].heat])

	# замки на стенах
	s = Weight.new({"seed": 3})
	var gates := s.cells.count(Weight.GATE)
	s.cells[6] = Weight.FREE; s.cells[5] = Weight.FREE; s.cells[4] = Weight.FREE
	put(s, 0, 4.5, 0.5)
	var bounced := has(run(s, 14, throwing(1, 0)) + run(s, 1, throwing(0, 0)) + run(s, 60), "bounce")
	ok("запертую стену не пробить, ядро отскакивает", gates > 12 and bounced == 1 and s.cells.count(Weight.GATE) == gates, [gates, bounced])
	ev = run(s, s.rules.gate - s.tick - 1)
	ok("до срока стены заперты", s.cells.count(Weight.GATE) == gates and has(ev, "gate") == 0)
	var irons := s.cells.count(Weight.IRON)
	ev = run(s, 70)
	ok("замки спали, остались кованые ящики", s.cells.count(Weight.GATE) == 0 and s.cells.count(Weight.IRON) == irons + gates and has(ev, "gate") == 1, [s.cells.count(Weight.GATE), s.cells.count(Weight.IRON)])

	# сундук
	s = clear({"chest": 200, "items": true})
	put(s, 0, 7.5, 4.5); put(s, 1, 9.5, 4.5); put(s, 2, 1, 8)
	block(s, 6, 4, Weight.CRATE); block(s, 6, 3, Weight.IRON); block(s, 8, 5, Weight.PILLAR)
	ev = run(s, 21)
	ok("сундук объявлен за три секунды", has(ev, "chest_soon") == 1)
	ev = run(s, 200)
	ok("упал в середину, ящики вокруг разнесло, колонна цела", s.cells[Weight.HUB] == Weight.CHEST and s.cells[Weight.HUB - 1] == Weight.FREE and s.cells[3 * 15 + 6] == Weight.FREE and s.cells[5 * 15 + 8] == Weight.PILLAR)
	ok("стоявшего под ним вынесло без урона", not s._blocked(s.players[0].x, s.players[0].y) and s.players[0].hp == 3, [s.players[0].x, s.players[0].y])
	put(s, 0, 4.5, 4.5); put(s, 1, 1, 1)
	var opened := []
	for n in 3:
		c = shot(s, 0, 5.0, 4.5, 2); c.ang = 0; s._speed(c, 460)
		opened.append(has(run(s, 60), "open"))
	ok("держит силу 4, внутри три разных усиления", opened == [0, 1, 0] and s.items.size() == 3 and s.cells[Weight.HUB] == Weight.FREE, [opened, s.items.size()])

	# дуэль
	s = Weight.new({"seed": 3})
	run(s, 60)
	s.players[2].alive = false
	run(s, 30)
	ok("втроём дуэли нет", s.duel == 0)
	s.players[3].alive = false
	ev = run(s, 100)
	ok("остались двое: ящики рассыпались, колонны и котлы стоят", has(ev, "duel") == 1 and not s.cells.has(Weight.CRATE) and not s.cells.has(Weight.IRON) and s.cells.has(Weight.PILLAR) and s.cells.has(Weight.BOILER))
	var h0 := s.cores[0].heat
	run(s, 60, HOLD)
	ok("в дуэли раскрутка в полтора раза быстрее", s.cores[0].heat - h0 >= 1250, s.cores[0].heat)

	# паровые решётки
	s = clear()
	put(s, 0, 7.5, 4.5); put(s, 1, 1, 8)
	s.grates[4 * 15 + 7] = 0
	ev = run(s, 239)
	ok("решётка сначала молчит и краснеет", has(ev, "steam") == 0 and s.players[0].hp == 3 and int(s.vent(4 * 15 + 7).x) == 1, [has(ev, "steam"), s.vent(4 * 15 + 7)])
	s.players[0].shover = 1; s.players[0].shoved = s.tick
	ev = run(s, 40)
	ok("потом бьёт паром на 1, удар засчитан толкнувшему", has(ev, "steam") == 1 and s.players[0].hp == 2 and ev.any(func(e): return e.e == "hit" and e.how == "steam" and e.by == 1), s.players[0].hp)
	for wait_ in [30, 100]:                           # ударом на решётку: зазевался - пар, успел сойти - цел
		s = clear()
		put(s, 1, 7.9, 4.5); put(s, 0, 10.5, 4.5)
		s.grates[4 * 15 + 7] = 0
		s.tick = 240 - wait_
		s._hit(s.players[1], 0, 1, "fly", -1000, 0, 79000, 45000)
		run(s, 12)
		var on: bool = absi(s.players[1].x - 75000) < 5500
		var away := [Weight.NONE, [100, 0, 0, -1, 0], Weight.NONE, Weight.NONE]
		run(s, 120, STAY if wait_ == 30 else away)
		ok("сбит на решётку, %s" % ["зазевался: пар снял ещё 1 и только 1", "сошёл: цел"][int(wait_ == 100)], on and s.players[1].hp == [1, 2][int(wait_ == 100)], [on, s.players[1].hp, s.players[1].x])
	s = clear()
	put(s, 0, 8.6, 4.5)
	s.grates[4 * 15 + 7] = 0
	run(s, 280)
	ok("рядом с решёткой безопасно", s.players[0].hp == 3)

	s = clear({"items": true})
	s.loot[4 * 15 + 5] = Weight.HEAT
	block(s, 5, 4, Weight.CRATE); s._break(4 * 15 + 5, 0)
	put(s, 0, 5.5, 4.5)
	run(s, 2)
	ok("усиление выпадает из ящика и подбирается", s.players[0].up[Weight.HEAT] == 1 and s.items.is_empty())
	s = clear()
	put(s, 0, 9.5, 2.5); put(s, 1, 1, 8)
	var i1 := block(s, 4, 2, Weight.BOILER); block(s, 7, 2, Weight.BOILER)
	s._light(i1, s.rules.fuse, 1)
	ev = run(s, s.rules.fuse - 2)
	ok("котёл шипит две секунды", has(ev, "blast") == 0 and s.rules.fuse == 120)
	ev = run(s, 60)
	ok("взрыв поджигает соседний котёл, цепь достаёт врага", has(ev, "blast") == 2 and s.players[0].hp == 1 and s.players[1].blasts == 1, [has(ev, "blast"), s.players[0].hp])
	s = clear()
	put(s, 0, 9.5, 2.5)
	i1 = block(s, 7, 2, Weight.BOILER); block(s, 8, 2, Weight.PILLAR)
	s._light(i1, 5, 1)
	run(s, 30)
	ok("за колонной взрыв не достаёт", s.players[0].hp == 3)

	# прижатый к колонне бросок не пролетает сквозь неё
	var through := 0
	for deg in range(0, 360, 5):
		s = clear()
		put(s, 0, 8.64, 4.4); put(s, 1, 1, 8)
		block(s, 9, 4, Weight.PILLAR)
		c = shot(s, 0, 8.64, 4.4, 2)
		c.ang = deg * Weight.N / 360; s._speed(c, 460)
		for t in 60:
			s.step(STAY)
			if c.state == Weight.FLY and s.at(c.x / 10000, c.y / 10000) == Weight.PILLAR: through += 1
	ok("сквозь колонну не пролетает и вплотную", through == 0, through)

	# карта: зеркальная, поровну начинки, из угла есть куда идти
	var even := true
	var full := 0
	for n in 60:
		var z := Weight.new({"seed": n, "arena": n % 5})
		for i in z.cells.size():
			var v := Vector2i(i % 15, i / 15)
			for q: Vector2i in Weight.mirrors(v):
				if z.cells[q.y * 15 + q.x] != z.cells[i] or z.loot.get(q.y * 15 + q.x, -1) != z.loot.get(i, -1): even = false
			if z.grates.has(i) != z.grates.has(Weight.mirrors(v).back().y * 15 + Weight.mirrors(v).back().x): even = false
			if z.cells[i] == Weight.CRATE or z.cells[i] == Weight.IRON: full += 1
		for p in z.players: if z._blocked(p.x, p.y): even = false
	ok("карта одинакова для всех углов", even)
	ok("котлов на карте четыре", range(6).all(func(n): return Array(Weight.new({"seed": n}).cells).count(Weight.BOILER) == 4))
	ok("ящиков на поле не меньше 70", full / 60 >= 70, full / 60)

	# пределы, борта, повторяемость
	var peak := [0, 0, 0]
	var marks := []
	var wrong := {"ядро в колонне": 0, "боец в ящике": 0, "за бортом": 0, "нечётный подвоз": 0}
	var leaks := 0                                    # до любого соперника нужно сломать хотя бы один кованый ящик
	for n in 60:
		var z := Weight.new({"seed": 500 + n, "arena": n % 5})
		var seen := {0: true}
		var q := [0]
		while not q.is_empty():
			var i: int = q.pop_back()
			for d in Weight.DIRS:
				var v := Vector2i(i % 15, i / 15) + d
				if (z.at(v.x, v.y) in [Weight.FREE, Weight.CRATE, Weight.IRON]) and not seen.has(v.y * 15 + v.x):
					seen[v.y * 15 + v.x] = true
					q.append(v.y * 15 + v.x)
		if seen.has(14) or seen.has(8 * 15) or seen.has(8 * 15 + 14): leaks += 1
	ok("четверти отделены запертыми стенами: раньше срока к сопернику не попасть", leaks == 0, leaks)

	for turn_ in 10:
		var z := Weight.new({"seed": 5, "arena": turn_ / 2})
		var bots := []
		for i in 4: bots.append(WeightBot.new(i, 77 + i, 0.6))
		var sum := 0
		var in_box := [0, 0, 0, 0]
		while not z.over:
			z.step(bots.map(func(v): return v.think(z)))
			for k in z.cores:
				sum = hash([sum, k.x, k.y, k.heat, k.state])
				if k.state == Weight.FLY and z.at(k.x / 10000, k.y / 10000) in [Weight.PILLAR, Weight.POST]: wrong["ядро в колонне"] += 1
				if (k.x < z.x0 or k.x > z.x1 or k.y < z.y0 or k.y > z.y1) and k.state != Weight.DRAG: wrong["за бортом"] += 1      # цепь тащит ядро из провала
			for p in z.players:
				for u in 3: peak[u] = maxi(peak[u], p.up[u])
				in_box[p.id] = in_box[p.id] + 1 if p.alive and z._blocked(p.x, p.y) else 0
				if p.alive and p.fall == 0 and (p.x < z.x0 or p.x > z.x1 or p.y < z.y0 or p.y > z.y1) and z.tick % 60 == 30: wrong["за бортом"] += 1
				if in_box[p.id] > 40: wrong["боец в ящике"] += 1
		marks.append([sum, z.tick, z.winner])
	ok("усиления не выше трёх уровней", peak.max() <= 3, peak)
	ok("матч повторяется до последнего числа", marks[0] == marks[1] and marks[2] == marks[3] and marks[4] == marks[5] and marks[6] == marks[7] and marks[8] == marks[9], marks)
	ok("никто не застревает и не вылетает", wrong.values().max() == 0, wrong)
	# обвал
	s = clear({"press": [4, 6, 8, 10]})
	put(s, 0, 0.5, 4.5); put(s, 1, 7.5, 4.5); put(s, 2, 0.5, 0.5); put(s, 3, 7.5, 1.5)
	s.players[2].safe = 30; s.players[2].struck = -500
	block(s, 0, 7, Weight.CRATE); block(s, 1, 7, Weight.CRATE)
	s.items = [{"x": 5000, "y": 25000, "kind": Weight.HEAT, "t": 0}]
	ev = run(s, 4 * 60)
	ok("за три секунды до обвала предупреждение, плиты ещё целы", has(ev, "warn") == 1 and s.x0 == 0 and s.players[0].hp == 3)
	ev = run(s, 1)
	ok("край упал: на красной плите минус одно, на целой ничего", s.x0 == 10000 and s.y0 == 10000 and s.players[0].hp == 2 and s.players[1].hp == 3 and s.players[3].hp == 3 and has(ev, "ruin") == 1, s.players.map(func(p): return p.hp))
	ok("неуязвимость рывка от обвала не спасает", s.players[2].hp == 2, s.players[2].hp)
	ok("ящик и усиление упали вместе с плитами", s.cells[7 * 15] == Weight.FREE and s.cells[7 * 15 + 1] == Weight.CRATE and s.items.is_empty())
	run(s, 40)
	ok("цепь вытащила на целый пол", s.players.all(func(p): return p.fall == 0 and s.inside(p.x, p.y) and not s._blocked(p.x, p.y)), s.players.map(func(p): return [p.x, p.y, p.fall]))
	s = clear({"press": [4, 6, 8, 10]})
	put(s, 0, 0.5, 4.5); put(s, 1, 7.5, 4.5)
	s.players[0].hp = 1; s.players[0].shover = 1; s.players[0].shoved = 200
	ev = run(s, 4 * 60 + 2)
	ok("столкнули на красную плиту: выбит, и засчитано тому, кто толкнул", not s.players[0].alive and s.players[1].kills == 1 and ev.any(func(e): return e.e == "wreck" and e.get("deep", false)), [s.players[0].alive, s.players[1].kills])
	s = clear({"press": [4, 6, 8, 10]})                 # ядро вернулось, пока тащит из провала, а кнопку уже отпустили
	put(s, 0, 0.5, 4.5)
	run(s, 4 * 60 + 1)
	s.cores[0].state = Weight.BACK; s.cores[0].by = 0; s.cores[0].x = s.players[0].x + 4000; s.cores[0].y = s.players[0].y
	run(s, 8, [[0, 0, 1, 500, 0, 0], Weight.NONE, Weight.NONE, Weight.NONE])
	run(s, 40)
	ok("из провала: кнопку отпустил - ядро не крутится само", s.players[0].core == -1 and s.cores[0].state == Weight.HOME, [s.players[0].core, s.cores[0].state])
	s = clear({"press": [4, 6, 8, 10], "god": 0})
	put(s, 0, 0.5, 4.5); s.players[0].hp = 1
	run(s, 4 * 60 + 60)
	ok("мастерская: бессмертный переживает и обвал", s.players[0].alive and s.inside(s.players[0].x, s.players[0].y))
	s = clear({"press": [4, 6, 8, 10]})
	shot(s, 0, 0.8, 4.5, 3); s.players[0].x = 75000; s.players[0].y = 45000
	s.tick = 239
	run(s, 60)
	ok("ядро над провалом возвращается к хозяину", s.cores[0].state == Weight.HOME, s.cores[0].state)
	s = clear({"press": [4, 6, 8, 10]})
	run(s, 11 * 60)
	ok("остаётся островок 7 на 5", s.x0 == 40000 and s.y0 == 20000 and s.final())
	ok("все живые стоят на нём", s.players.all(func(p): return not p.alive or s.inside(p.x, p.y)))
	var duel := func(t: int, interval: int) -> Weight:
		var z := clear({"duel": true, "duel_step": interval})
		z.tick = t * Weight.TPS - 1
		z.players[2].alive = false
		z.players[3].alive = false
		z.step(STAY)
		return z
	ok("остались двое: край рушится раньше, но не позже срока", duel.call(60, 12).rules.press == [72, 84, 96, 108] and duel.call(94, 12).rules.press == [100, 112, 124, 136] and duel.call(60, 0).rules.press == [100, 120, 140, 160])
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit(mini(bad, 1))
