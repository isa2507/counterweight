extends SceneTree
## Соперники играют честно: видят с задержкой человека, не знают чужих кнопок, ходят и бьют по общим правилам.
## И расстановка восьмерых: у каждого места равные шансы достаться игроку. godot --headless -s tests/pc_bots.gd
const U := Weight.U
var bad := 0
func ok(what: String, yes: bool, info: Variant = "") -> void:
	if not yes: bad += 1
	print(("  да  " if yes else "  НЕТ ") + what + ("" if yes else "  <- %s" % [info]))

func make() -> Weight:
	var s := Weight.new({"desktop": true, "duel_mode": true, "seed": 17})
	s.cells.fill(Weight.FREE)
	s.players[0].x = 25000
	s.players[0].y = 35000
	s.players[1].x = 65000
	s.players[1].y = 35000
	return s

func bot(s: Weight, id := 0, skill := 0.95) -> WeightBot:
	var b := WeightBot.new(id, 541, skill)
	b.pc = true
	b._observe(s)
	return b

func idle(s: Weight) -> Array: return range(s.PLAYERS).map(func(_i: int) -> Array: return Weight.NONE)

func fly(s: Weight, c: Weight.Core, x: int, y: int, power: int) -> void:
	c.state = Weight.FLY
	c.by = c.id
	c.x = x
	c.y = y
	c.ang = Weight.N / 2
	c.left = 90000
	c.power = power
	c.heat = s.rules.steps[power - 1]
	c.born = s.tick
	s._speed(c, s.rules.fly[power - 1])

func _init() -> void:
	eyes()
	aim()
	back()
	guard()
	places()
	time_up()
	print("ИТОГ: " + ("всё прошло" if bad == 0 else "ошибок %d" % bad))
	quit(mini(bad, 1))

func eyes() -> void:
	var s := make()
	var q := s.players[1]
	var b := bot(s)
	var was := b._position(s, q)
	q.x = 30000
	q.y = 65000
	q.recover = 80
	for t in range(1, b.react):
		s.tick = t
		b._observe(s)
	ok("чужое движение не видно раньше времени реакции", b._position(s, q) == was and b._remaining(s, b._state(s, q), WeightBot.SRECOVER) == 0, [b._position(s, q), was])
	for t in range(b.react, b.react + 5):
		s.tick = t
		b._observe(s)
	ok("а потом видно", b._position(s, q) == Vector2(q.x, q.y) and b._remaining(s, b._state(s, q), WeightBot.SRECOVER) > 0)
	s = make()
	var p := s.players[0]
	b = bot(s)
	var c := s.cores[1]
	fly(s, c, 50000, p.y, 1)
	c.born = 0
	ok("летящее ядро замечает не сразу", b._threat(s, p) == null)
	s.tick = b.react
	ok("замечает через время реакции", b._threat(s, p) == c)
	c.state = Weight.BACK
	ok("возврат ядра - новое событие, к нему привыкает заново", b._threat(s, p) == null)

func aim() -> void:
	ok("упреждение: враг убегает, подходит, идёт поперёк", absf(WeightBot.intercept_ticks(Vector2(10000, 0), Vector2(100, 0), 500) - 25.0) < 0.01 and absf(WeightBot.intercept_ticks(Vector2(10000, 0), Vector2(-100, 0), 500) - 10000.0 / 600.0) < 0.01 and absf(WeightBot.intercept_ticks(Vector2(10000, 0), Vector2(0, 300), 500) - 25.0) < 0.01)
	ok("недостижимое не выдумывает", WeightBot.intercept_ticks(Vector2(10000, 0), Vector2(800, 0), 500) < 0)
	var s := make()
	var p := s.players[0]
	var q := s.players[1]
	p.x = 9000
	p.y = 20000
	q.x = 9000
	q.y = 50000
	s.cells[3 * s.W + 1] = Weight.PILLAR
	var b := bot(s)
	var bank := b._desktop_bank(s, p, 2)
	ok("за столбом находит настоящий бросок от стены", not b._line(s, p, Weight.angle(0, 30000), 2, Vector2(q.x, q.y)) and bank >= 0, bank)
	if bank < 0: return
	var own := s.cores[0]
	s._hold(p, own)
	own.heat = s.rules.steps[1]
	p.aim = bank
	s._throw(p, false)
	for i in 80: s.step(idle(s))
	ok("и он попадает", q.hp < int(s.rules.hp), q.hp)
	var heavy := bot(make(), 0, 0.8)
	heavy.load_ = [0.0, 0.2, 6.0]
	var quick := bot(make(), 0, 0.8)
	quick.load_ = [1.0, 0.4, 0.0]
	var a := [0, 0, 0]
	var z := [0, 0, 0]
	s = make()
	for i in 160:
		heavy._desktop_plan(s, s.players[0], s.players[1])
		a[heavy.want - 1] += 1
		quick._desktop_plan(s, s.players[0], s.players[1])
		z[quick.want - 1] += 1
	ok("повадки держатся: Колокол копит силу 3, Шип её не выбирает", a[2] >= 115 and a[0] == 0 and z[0] >= 90 and z[2] == 0, [a, z])
	for up in [0, 3]:
		s = make()
		s.players[1].up[Weight.HEAT] = up
		b = bot(s, 1, 0.3)
		b.tutor = true
		b.sleep = 0
		var power := 0
		for i in 90:
			s.step([Weight.NONE, b.think(s)])
			for e: Dictionary in s.events: if e.e == "throw" and e.p == 1: power = e.power
			if power > 0: break
		ok("на уроке бросает слабо, жар %d" % up, power == 1, power)

func back() -> void:
	var s := make()
	var p := s.players[0]
	var q := s.players[1]
	q.x = 45000
	var c := s.cores[0]
	c.state = Weight.LIE
	c.by = 0
	c.x = 65000
	c.y = p.y
	c.t = 100
	var b := bot(s)
	b.yanks = 8.0
	var at_once := b._recall_choice(s, p, c)
	var when := -1
	for t in range(1, 30):
		s.tick = t
		b._observe(s)
		if b._recall_choice(s, p, c):
			when = t
			break
	ok("возврат в спину решает не мгновенно", not at_once and when >= 3, when)
	var inp := idle(s)
	inp[0] = [0, 0, 1, 0, 0, 0, 0]
	s.step(inp)
	for i in 35: s.step(idle(s))
	ok("и бьёт силой 1, как у всех", q.hp == int(s.rules.hp) - 1, q.hp)
	b.pause = 0.3
	s = make()
	p = s.players[0]
	c = s.cores[0]
	c.state = Weight.LIE
	c.by = 0
	c.x = 65000
	c.y = p.y
	c.t = 100
	b = bot(s)
	b.pause = 0.3
	var free := b._quick_return(p, c)
	c.stuck = 20
	var jam := b._quick_return(p, c)
	c.stuck = 0
	p.recover = 10
	ok("Шип быстро подбирает ядро, но застрявшее и усталость не обходит", free and not jam and not b._quick_return(p, c))

func guard() -> void:
	var s := make()
	var p := s.players[0]
	var c := s.cores[1]
	fly(s, c, p.x + 10000, p.y, 3)
	var b := bot(s)
	ok("раскалённое ядро в упор слабым броском не сбивает", not b._counter(s, p, c))
	fly(s, c, p.x + 40000, p.y, 1)
	ok("лёгким замахом не отбивает", not b._counter(s, p, c))
	var own := s.cores[0]
	own.state = Weight.HOLD
	own.wound = 60
	own.heat = s.rules.steps[1]
	p.core = 0
	ok("заряженным отбивает", b._counter(s, p, c))
	own.rim = 100
	ok("без обода не пробует", not b._counter(s, p, c))
	own.rim = 0
	own.state = Weight.HOME
	own.heat = 0
	p.core = -1
	var way := b._aside(s, p, c, Vector2(c.vx, c.vy))
	ok("уходит в сторону от линии", absf(way.y) > 0.6, way)
	s.cells[s.cell(p.x + 10000, p.y)] = Weight.PILLAR
	var dash := b._dive(s, p, Vector2.RIGHT)
	var far := float(Weight.per(s.rules.dash_v)) * int(s.rules.dash)
	var legal := dash != Vector2.ZERO
	for i in range(1, 7):
		var at := Vector2(p.x, p.y) + dash * far * i / 6.0
		if s._blocked(int(at.x), int(at.y)) or not s.inside(int(at.x), int(at.y)): legal = false
	ok("рывок в столб не делает", legal and dash.dot(Vector2.RIGHT) < 0.99, dash)

## Восемь мест по кругу: поле то же, меняется только, кто где стоит.
func places() -> void:
	var shifts := []
	var fine := true
	for m in 8:
		var rules := {"desktop": true, "big": 2, "seed": 400 + m, "arena": m % 5, "map": m % 3}
		var a := Weight.new(rules.duplicate())
		var shift := Weight.spawn_shift(400 + m)
		shifts.append(shift)
		rules["spawn_shift"] = shift
		var b := Weight.new(rules)
		if hash([a.cells, a.loot, a.grates, a.ice, a.dice, a.map]) != hash([b.cells, b.loot, b.grates, b.ice, b.dice, b.map]): fine = false
		for p in b.players:
			if Vector2i(p.x, p.y) != a.STARTS[(p.id + shift) % 8] or b._blocked(p.x, p.y) or b.grates.has(b.cell(p.x, p.y)): fine = false
	var all := shifts.duplicate()
	all.sort()
	ok("поле не меняется, места честные, за восемь боёв игрок стоит на всех восьми", fine and all == range(8), shifts)
	var same := true
	for r: Dictionary in [{"big": 1, "seed": 401}, {"desktop": true, "seed": 401}, {"desktop": true, "duel_mode": true, "seed": 401}]:
		var one := Weight.new(r.duplicate())
		var two := Weight.new(r.merged({"spawn_shift": 4}))
		for p in one.players: if [p.x, p.y] != [two.players[p.id].x, two.players[p.id].y]: same = false
	ok("телефон, малое поле и дуэль места не меняют", same)

## Время вышло: места по здоровью, потом по выбитым, при полном равенстве победителя нет.
func time_up() -> void:
	for c: Array in [[[1, 3, 2], 0, 1, [3, 1, 2]], [[3, 3, 1], 0, -1, [2, 2, 3]], [[3, 2, 2], 1, 0, [1, 3, 2]]]:
		var s := Weight.new({"big": 1, "desktop": true, "blocks": false, "items": false, "seed": 1})
		for i in 3: s.players[i].hp = c[0][i]
		s.players[2].kills = c[1]
		for i in range(3, 8):
			s.players[i].alive = false
			s.players[i].hp = 0
			s.players[i].place = i + 1
		s.tick = int(s.rules.limit) * Weight.TPS
		s._end()
		var got := [s.players[0].place, s.players[1].place, s.players[2].place]
		ok("время вышло, здоровье %s: места %s" % [c[0], c[3]], s.winner == c[2] and got == c[3], [s.winner, got])
