extends SceneTree
## Движок боя на компьютере, одни правила, без сцены: godot --headless -s tests/pc_engine.gd
var bad := 0
func ok(what: String, yes: bool, info: Variant = "") -> void:
	if not yes: bad += 1
	print(("  да  " if yes else "  НЕТ ") + what + ("" if yes else "  <- %s" % [info]))

const Q := Weight.Q                   # четверть круга: вниз

## Пустое поле, боец посередине, соперники по углам и не мешают.
func make(change := {}) -> Weight:
	var s := Weight.new({"desktop": true, "blocks": false, "items": false, "chest": 0, "duel": false, "gate": 0, "walls": false}.merged(change, true))
	s.cells.fill(Weight.FREE)
	s.players[0].x = 70000
	s.players[0].y = 45000
	s.players[0].face = 0
	return s

## n тиков с одним и тем же вводом: ход, кнопка, прицел, отбор, к ядру, рывок. Разовые кнопки жмутся только в первый.
var stand := false                    # блок держат, а не жмут
func go(s: Weight, n: int, way := Vector2i.ZERO, held := 0, aim := -1, grab := 0, pull := 0, dash := 0) -> Array:
	var all := []
	for t in n:
		var inp := range(s.PLAYERS).map(func(_i: int) -> Array: return Weight.NONE)
		inp[0] = [way.x, way.y, held, aim, grab if t == 0 or stand else 0, pull if t == 0 else 0, dash if t == 0 else 0]
		s.step(inp)
		all += s.events.duplicate()
	return all
func has(ev: Array, e: String) -> int: return ev.filter(func(v: Dictionary) -> bool: return v.e == e and v.get("p", 0) == 0).size()
func off(a: int, b: int) -> int: return absi(Weight.turn(a - b))

## Чужое ядро летит в бойца справа с силой power, коснётся примерно через soon тиков.
func shot(s: Weight, power: int, soon: int, from := 0) -> Weight.Core:
	var c := s.cores[1]
	c.power = power
	c.heat = s.rules.steps[power - 1]
	c.state = Weight.FLY
	c.by = 1
	c.left = 200000
	c.bounces = 0
	c.ang = (from + Weight.N / 2) & (Weight.N - 1)
	s._speed(c, s.rules.fly[power - 1])
	var p := s.players[0]
	var way := Weight.CR + Weight.PR + Weight.root(c.vx * c.vx + c.vy * c.vy) * soon
	c.x = p.x + Weight.co(from) * way / Weight.ONE
	c.y = p.y + Weight.si(from) * way / Weight.ONE
	return c

## Моё ядро уже летит направо с силой power.
func mine(s: Weight, power: int) -> void:
	var c := s.cores[0]
	c.power = power
	c.heat = s.rules.steps[power - 1]
	c.state = Weight.FLY
	c.by = 0
	c.left = 200000
	c.ang = 0
	c.x = s.players[0].x
	c.y = s.players[0].y
	s._speed(c, s.rules.fly[power - 1])

func _init() -> void:
	legs()
	hands()
	dashes()
	guard()
	rest()
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit(mini(bad, 1))

func legs() -> void:
	var s := make()
	var p := s.players[0]
	var top: int = Weight.per(s.rules.walk)
	go(s, 1, Vector2i(100, 0))
	ok("первый же тик двигает бойца", p.vx > 0, p.vx)
	go(s, 3, Vector2i(100, 0))
	ok("полный ход за 4 тика", p.vx >= top - 2, [p.vx, top])
	go(s, 1, Vector2i(-100, 0))
	var turned := 1
	while p.vx > -top + 2 and turned < 30:
		go(s, 1, Vector2i(-100, 0))
		turned += 1
	ok("разворот на полный ход не дольше 6 тиков", turned <= 6, turned)
	go(s, 3)
	ok("отпустил - встал за 3 тика", p.vx == 0 and p.vy == 0, [p.vx, p.vy])
	go(s, 10, Vector2i(100, 100))
	ok("по диагонали не быстрее, чем прямо", Weight.root(p.vx * p.vx + p.vy * p.vy) <= top + 2, [p.vx, p.vy, top])
	s = make()
	p = s.players[0]
	go(s, 8, Vector2i(-100, 0), 0, Q)
	ok("бежит влево, а смотрит на курсор", p.vx < 0 and p.face == Q, [p.vx, p.face])
	go(s, 1, Vector2i(-100, 0))
	ok("курсора нет - смотрит, куда бежит", off(p.face, Weight.N / 2) < 4, p.face)
	s = make()
	for y in s.H: s.cells[y * s.W + 9] = Weight.PILLAR
	go(s, 90, Vector2i(100, 0))
	ok("в стену не заходит", s.players[0].x <= 90000 - Weight.BR, s.players[0].x)

func hands() -> void:
	var s := make()
	var p := s.players[0]
	var c := s.cores[0]
	go(s, 1, Vector2i.ZERO, 1, 0)
	ok("нажал - ядро в руках в тот же тик", p.core == 0 and c.state == Weight.HOLD)
	go(s, 30, Vector2i.ZERO, 1, 0)
	var ev := go(s, 1, Vector2i.ZERO, 0, Q)
	ok("отпустил - летит в тот же тик и туда, куда смотрел курсор", has(ev, "throw") == 1 and c.ang == Q, [has(ev, "throw"), c.ang])
	s = make()
	p = s.players[0]
	c = s.cores[0]
	go(s, 1, Vector2i.ZERO, 1, 0)
	go(s, 1, Vector2i.ZERO, 0, Q)
	ev = go(s, 12, Vector2i.ZERO, 0, Weight.N / 2)
	ok("щелчок: бросок ждёт замах и летит туда, куда щёлкнули", p.throws == 1 and c.ang == Q, [p.throws, c.ang])
	# рука занята после броска: нажатие не теряется
	s = make()
	p = s.players[0]
	c = s.cores[0]
	p.recover = 8
	go(s, 1, Vector2i.ZERO, 1, 0)
	go(s, 1, Vector2i.ZERO, 0, Q)
	ok("рано щёлкнул - ещё ждёт", p.throws == 0 and p.core < 0, [p.throws, p.core])
	go(s, 16, Vector2i.ZERO, 0, 0)
	ok("и срабатывает сам, в ту же сторону", p.throws == 1 and c.ang == Q, [p.throws, c.ang])
	s = make()
	p = s.players[0]
	p.recover = 40
	go(s, 1, Vector2i.ZERO, 1, 0)
	go(s, 60, Vector2i.ZERO, 0, 0)
	ok("щёлкнул слишком рано - внезапного броска потом нет", p.throws == 0 and p.core < 0, p.throws)
	s = make()
	p = s.players[0]
	p.recover = 40
	go(s, 41, Vector2i.ZERO, 1, 0)
	ok("а удержанная кнопка ждёт сколько нужно", p.core == 0, p.core)
	# возврат
	s = make()
	p = s.players[0]
	c = s.cores[0]
	c.state = Weight.LIE
	c.t = 200
	c.x = 120000
	c.y = p.y
	p.recover = 6
	go(s, 1, Vector2i.ZERO, 1, 0)
	ev = go(s, 8, Vector2i.ZERO, 0, 0)
	ok("возврат, нажатый рано, тоже не теряется", has(ev, "back") == 1, ev)
	go(s, 90)
	ok("после возврата чужого броска не случается", p.throws == 0 and c.state == Weight.HOME, [p.throws, c.state])
	s = make()
	p = s.players[0]
	c = s.cores[0]
	c.state = Weight.LIE
	c.t = 200
	c.x = 110000
	c.y = p.y
	go(s, 80, Vector2i.ZERO, 1, 0)
	ok("держишь кнопку, пока ядро возвращается - замах начинается сразу", p.core == 0 and c.heat > 0, [p.core, c.heat])
	s = make()
	p = s.players[0]
	go(s, 1, Vector2i.ZERO, 1, 0)
	go(s, 1, Vector2i.ZERO, 0, Weight.CANCEL)
	go(s, 20)
	ok("отмена не бросает", p.throws == 0 and p.core < 0, p.throws)

func dashes() -> void:
	var s := make()
	var p := s.players[0]
	go(s, 30, Vector2i.ZERO, 1, 0)
	go(s, 1, Vector2i.ZERO, 0, 0)
	ok("бросил: рука занята", p.recover > 0, p.recover)
	var ev := go(s, 1, Vector2i(0, 100), 0, 0, 0, 0, 1)
	ok("рывок сразу после броска", has(ev, "dash") == 1 and p.dash > 0, [p.recover, p.dash])
	go(s, s.rules.dash, Vector2i(0, 100))
	ok("из рывка выходит бегом", p.vy >= Weight.per(s.rules.walk) - 3, p.vy)
	s = make()
	p = s.players[0]
	p.dash_cd = 8
	ev = go(s, 1, Vector2i(100, 0), 0, -1, 0, 0, 1)
	ok("рывок ещё не готов", has(ev, "dash") == 0)
	ev = go(s, 9, Vector2i(100, 0))
	ok("нажатый рано рывок срабатывает, как только готов", has(ev, "dash") == 1, p.dash_cd)
	s = make()
	p = s.players[0]
	p.dash_cd = 60
	ev = go(s, 90, Vector2i(100, 0), 0, -1, 0, 0, 1)
	ok("а нажатый задолго не срабатывает сам", has(ev, "dash") == 0)
	s = make()
	p = s.players[0]
	go(s, 1, Vector2i.ZERO, 0, Q, 0, 0, 1)
	ok("стоишь - рывок летит к курсору", p.dy > 0 and absi(p.dx) < 5, [p.dx, p.dy])
	s = make()
	p = s.players[0]
	go(s, 1, Vector2i(-100, 0), 0, Q, 0, 0, 1)
	ok("бежишь - рывок летит туда, куда бежишь", p.dx < 0 and absi(p.dy) < 5, [p.dx, p.dy])
	s = make()
	p = s.players[0]
	var c := s.cores[0]
	go(s, 1, Vector2i.ZERO, 1, 0)
	c.heat = s.rules.steps[2] + 50
	ev = go(s, 1, Vector2i(0, 100), 1, 0, 0, 0, 1)
	ok("рывок не бросает ядро, но сильный замах остывает до лёгкого", p.core == 0 and s.level(c.heat) == 1 and has(ev, "damp") == 1, [p.core, c.heat])
	ev = go(s, 3, Vector2i(0, 100), 0, 0)
	ok("отпустил посреди рывка - полетит, когда он кончится", p.throws == 0 and p.late, [p.throws, p.late])
	ev = go(s, s.rules.dash, Vector2i(0, 100), 0, Weight.N / 2)
	ok("и туда, куда смотрел курсор", p.throws == 1 and off(c.ang, 0) < 3, [p.throws, c.ang])
	s = make()
	p = s.players[0]
	c = shot(s, 3, 4)
	go(s, 12, Vector2i(0, 100), 0, 0, 0, 0, 1)
	ok("в рывке ядро проходит насквозь", p.hp == s.rules.hp, p.hp)

func guard() -> void:
	var s := make()
	var p := s.players[0]
	var ev := go(s, 20, Vector2i.ZERO, 1, 0)
	ev = go(s, 1, Vector2i.ZERO, 1, 0, 1)
	ok("отбор прямо из замаха: ядро гаснет, щит уже открыт", p.grab > 0 and p.core < 0 and s.cores[0].state == Weight.HOME and has(ev, "grab") == 1, [p.grab, p.core])
	for power in [1, 3]:
		s = make()
		p = s.players[0]
		shot(s, power, 2)
		ev = go(s, 6, Vector2i.ZERO, 0, 0, 1)
		ok("блок в последний миг, сила %d: ядро в руках, сила прежняя" % power, p.precisions == 1 and p.core == 1 and p.hp == s.rules.hp and s.level(s.cores[1].heat) == power, [p.precisions, p.core, p.hp])
		ok("перехват стоит пластин щита: сила %d" % power, p.wear == (1 if power == 1 else 0) and (p.bare > 0) == (power == 3) and (p.open > 0) == (power == 3), [p.wear, p.bare, p.open])
		if power == 3:
			ev = go(s, 1, Vector2i.ZERO, 1, 0)
			ev = go(s, 2, Vector2i.ZERO, 0, 0)
			ok("поймал смертельное - шатает, сразу не бросить", s.cores[1].state == Weight.HOLD, s.cores[1].state)
			go(s, int(s.rules.crack))
			ok("отпустило - бросок ушёл сам", s.cores[1].state != Weight.HOLD and s.cores[1].by == 0, [s.cores[1].state, s.cores[1].by])
			continue
		ev = go(s, 1, Vector2i.ZERO, 1, 0)
		ev = go(s, 2, Vector2i.ZERO, 0, 0)
		ok("щёлкнул - летит назад сразу", s.cores[1].state == Weight.FLY and s.cores[1].by == 0, [s.cores[1].state, s.cores[1].by])
	stand = true
	s = make()
	p = s.players[0]
	var c := shot(s, 1, 25)
	ev = go(s, 40, Vector2i.ZERO, 0, 0, 1)
	ok("поднятый заранее блок держит лёгкий удар", p.hp == s.rules.hp and p.core < 0 and p.guards == 1 and has(ev, "guard") == 1, [p.hp, p.core, p.guards])
	ok("ядро нападавшего осталось лежать", c.state == Weight.LIE and s.players[1].core < 0, c.state)
	s = make()
	p = s.players[0]
	c = shot(s, 2, 25)
	ev = go(s, 40, Vector2i.ZERO, 0, 0, 1)
	ok("сильный удар блок пробивает: минус одно деление, а не два", p.hp == s.rules.hp - 1 and p.guards == 0, [p.hp, p.guards])
	for hp: int in [int(s.rules.hp), 3, 2, 1]:
		s = make()
		p = s.players[0]
		p.hp = hp
		c = shot(s, 3, 25)
		ev = go(s, 40, Vector2i.ZERO, 0, 0, 1)
		ok("смертельный в блок при здоровье %d: %s" % [hp, "минус два, но не насмерть" if hp > 1 else "выбит"], p.hp == (maxi(1, hp - 2) if hp > 1 else 0) and p.alive == (hp > 1), [p.hp, p.alive])
	# прочность щита: три лёгких, сильный за два, смертельный выбивает сразу
	s = make()
	p = s.players[0]
	for n in 3:
		c = shot(s, 1, 25)
		ev = go(s, 40, Vector2i.ZERO, 0, 0, 1)
		ok("лёгкий удар по блоку, %d-й подряд" % (n + 1), p.hp == s.rules.hp and p.wear == [1, 2, 0][n] and has(ev, "unshield") == int(n == 2), [p.hp, p.wear, has(ev, "unshield")])
		if n < 2: s.cores[1].state = Weight.HOME
	ok("щит выбит: шатает и блока нет", p.bare > 0 and p.grab == 0 and p.grab_cd > 180, [p.bare, p.grab, p.grab_cd])
	go(s, 60, Vector2i.ZERO, 0, 0, 1)
	ok("пока щита нет, стойку не поднять", p.grab == 0 and not s.can_dash(p) == (p.open > 0), [p.grab, p.open])
	go(s, int(s.rules.crack_cd))
	go(s, 2, Vector2i.ZERO, 0, 0, 1)
	ok("через четыре секунды щит снова целый", p.grab > 0 and p.wear == 0 and p.bare == 0, [p.grab, p.wear, p.bare])
	for power in [2, 3]:
		s = make()
		p = s.players[0]
		shot(s, power, 25)
		ev = go(s, 40, Vector2i.ZERO, 0, 0, 1)
		ok("сила %d в блок: пластины и тряска" % power, p.wear == (2 if power == 2 else 0) and has(ev, "unshield") == int(power == 3), [p.wear, p.open])
	s = make()
	p = s.players[0]
	p.wear = 2
	p.wear_t = int(s.rules.guard_mend)
	go(s, int(s.rules.guard_mend) - 1)
	ok("пластина возвращается не раньше четырёх секунд", p.wear == 2, p.wear)
	go(s, 2)
	ok("и возвращается по одной", p.wear == 1, p.wear)
	# пустая стойка, ложный замах и толчок
	stand = false
	s = make()
	p = s.players[0]
	go(s, 20, Vector2i.ZERO, 0, 0, 1)
	ok("поднял щит зря: секунду без блока", p.grab == 0 and p.grab_cd > 40 and p.grab_cd <= int(s.rules.guard_idle), [p.grab, p.grab_cd])
	s = make()
	p = s.players[0]
	go(s, 20, Vector2i.ZERO, 1, 0)
	ev = go(s, 12, Vector2i.ZERO, 0, 0, 1)
	ok("ложный замах: ядро дома, щит не расплачивается", s.cores[0].state == Weight.HOME and has(ev, "feint") == 1 and p.grab == 0 and p.grab_cd < 9 and p.open == 0, [s.cores[0].state, has(ev, "feint"), p.grab_cd])
	go(s, 10, Vector2i.ZERO, 1, 0)
	ok("и сразу можно замахнуться снова", p.core == 0, p.core)
	stand = true
	var foe := s.players[1]
	for w: Array in [[12000, 0, 1], [12000, Q, 0], [19000, 0, 0]]:
		s = make()
		p = s.players[0]
		foe = s.players[1]
		foe.x = p.x + Weight.co(w[1]) * w[0] / Weight.ONE
		foe.y = p.y + Weight.si(w[1]) * w[0] / Weight.ONE
		var from := foe.x
		for t in 20: s.step([[0, 0, 0, 0, 0, 0, 0], [0, 0, 1, 2048, 0, 0, 0], Weight.NONE, Weight.NONE])
		var was := foe.core
		s.step([[0, 0, 0, 0, 1, 0, 0], [0, 0, 1, 2048, 0, 0, 0], Weight.NONE, Weight.NONE])
		ev = []
		for t in 6:
			s.step([[0, 0, 0, 0, 2, 0, 0], [0, 0, 1, 2048, 0, 0, 0], Weight.NONE, Weight.NONE])
			ev.append_array(s.events)
		ok("толчок: враг в %d, сбоку на %d - %s" % [w[0], w[1], "достал" if w[2] else "мимо"], was == 1 and has(ev, "bash") == 1 and ev.filter(func(v: Dictionary) -> bool: return v.e == "bashed" and v.p == 1).size() == w[2] and (foe.core < 0) == (w[2] == 1) and (p.open > 0) == (w[2] == 0) and foe.hp == s.rules.hp and foe.wear == w[2], [was, has(ev, "bash"), ev.filter(func(v: Dictionary) -> bool: return v.e == "bashed" and v.p == 1).size(), foe.core, p.open, foe.wear])
		if w[2]:
			for t in 30: s.step([[0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 2048, 0, 0, 0], Weight.NONE, Weight.NONE])
			ok("отбросило клетку-полторы, а не через поле", foe.x - from > 7000 and foe.x - from < 20000, foe.x - from)
	# ядро о ядро: пластина на заряженном сбивает слабое и снимает ступень с равного; нет ни одной - летят насквозь
	# [моя сила, чужая, моя пластина, чужая, сшиблись, сколько снято с меня]
	for q: Array in [[1, 1, 0, 0, false, 1], [1, 2, 0, 0, true, 2], [2, 1, 0, 0, true, 0], [2, 2, 0, 0, true, 1], [2, 2, 200, 0, true, 2], [2, 2, 0, 200, true, 1], [2, 2, 200, 200, false, 2],
		[2, 1, 200, 0, false, 1], [2, 3, 0, 0, true, 3], [3, 2, 0, 0, true, 0], [3, 3, 0, 0, true, 0]]:
		s = make()
		p = s.players[0]
		s.players[1].safe = 999                      # считаем только удар по мне
		shot(s, q[1], 30)
		s.cores[1].rim = q[3]
		mine(s, q[0])
		s.cores[0].rim = q[2]
		ev = go(s, 60, Vector2i.ZERO)
		ok("ядро в ядро %s" % [q], (has(ev, "clash") == 1) == q[4] and int(s.rules.hp) - p.hp == q[5] and p.wear == 0, [has(ev, "clash"), p.hp, p.wear])
		if q == [2, 2, 0, 0, true, 1]:
			ok("ослабленный бросок не считается промахом", ev.filter(func(v: Dictionary) -> bool: return v.e == "whiff").is_empty() and p.tied == 0, p.tied)
		if q == [3, 2, 0, 0, true, 0]:
			ok("пробил и летит дальше с полной силой", s.cores[0].state in [Weight.FLY, Weight.LIE] and ev.filter(func(v: Dictionary) -> bool: return v.e == "whiff").is_empty(), s.cores[0].state)
			ok("пластины сгорели у обоих", s.cores[0].rim > 0 and s.cores[1].rim > 0, [s.cores[0].rim, s.cores[1].rim])
			go(s, int(s.rules.rim), Vector2i.ZERO)
			ok("за четыре секунды пластины собрались", s.cores[0].rim == 0 and s.cores[1].rim == 0, [s.cores[0].rim, s.cores[1].rim])
	s = make()                                       # пролетели рядом, не коснувшись
	shot(s, 2, 30)
	mine(s, 2)
	s.cores[0].y += 7000
	ok("рядом - не отбил", has(go(s, 40, Vector2i.ZERO), "clash") == 0, 0)
	# отозвал смертельный с полдороги: ядро бьёт назад, но усталость остаётся
	for q: Array in [[3, true], [2, false]]:
		s = make()
		p = s.players[0]
		s.players[1].y += 60000
		mine(s, q[0])
		s.cores[0].full = true
		s.cores[0].cast = q[0]
		go(s, 10, Vector2i.ZERO)
		p.recover = 0
		ev = go(s, 3, Vector2i.ZERO, 1)
		ok("отозвал бросок силы %d" % q[0], has(ev, "back") == 1 and (p.tired > 0) == q[1] and has(ev, "tire") == int(q[1]), [has(ev, "back"), p.tired])
	# Таран: поднятый щит спереди останавливает и открывает таранщика, сзади не помогает; последнее деление не снимает
	for q: Array in [[0, 0, 5, 1, true], [2048, 0, 3, 0, false], [-1, 4, 1, 0, false], [-1, 0, 3, 0, false]]:      # [куда смотрит щит (-1 нет), сколько уже потеряно, сколько останется, пластин сбито, остановлен]
		s = make()
		p = s.players[0]
		foe = s.players[1]
		p.hp -= q[1]
		foe.x = p.x + 14000
		foe.y = p.y
		foe.up = [3, 0, 0]
		foe.forge = Weight.SPEED
		foe.charge = 3
		ev = []
		for t in 24:
			s.step([[0, 0, 0, maxi(0, q[0]), int(q[0] >= 0), 0, 0], [-100, 0, 0, 2048, 0, 0, int(t == 10)], Weight.NONE, Weight.NONE])
			ev += s.events.duplicate()
		ok("таран %s" % [q], p.hp == q[2] and p.wear == q[3] and (has(ev, "ram_stop") == 1) == q[4] and (foe.open > 0) == q[4] and has(ev, "ram_soft") == int(q[1] == 4), [p.hp, p.wear, has(ev, "ram_stop"), foe.open, has(ev, "ram_soft")])
	# ложный замах не бесплатный: новый начнётся чуть позже
	s = make()
	p = s.players[0]
	go(s, 20, Vector2i.ZERO, 1, 0)
	go(s, 1, Vector2i.ZERO, 0, 0, 1)
	var wait := 0
	while p.core < 0 and wait < 60:
		go(s, 1, Vector2i.ZERO, 1, 0)
		wait += 1
	ok("после обмана новый замах через %d тиков" % wait, wait >= int(s.rules.feint_cost) - 2 and wait <= int(s.rules.feint_cost) + 12, wait)
	# ранил один, добил другой: помощь
	s = make()
	s._hit(s.players[1], 0, 2, "fly", 1, 0, 0, 0)
	s.players[1].safe = 0
	s._hit(s.players[1], 2, 5, "fly", 1, 0, 0, 0)
	ok("ранил, а добил другой - помощь, добившему выбитый", s.players[0].helps == 1 and s.players[0].kills == 0 and s.players[2].kills == 1 and s.players[2].helps == 0, [s.players[0].helps, s.players[2].kills])
	s = make()
	s._hit(s.players[1], 0, 2, "fly", 1, 0, 0, 0)
	s.players[1].safe = 0
	s.tick += Weight.HELP + 5
	s._hit(s.players[1], 2, 5, "fly", 1, 0, 0, 0)
	ok("ранил давно - не помощь", s.players[0].helps == 0, s.players[0].helps)
	# сбросил замах, когда в тебя уже летит: это не ложный замах, щит стоит полную цену
	for near_ in [false, true]:
		s = make()
		p = s.players[0]
		go(s, 14, Vector2i.ZERO, 1)
		if near_:
			shot(s, 1, 24)
			s.cores[1].y += 5500
		ev = go(s, 2, Vector2i.ZERO, 1, 0, 1)
		ev.append_array(go(s, 12, Vector2i.ZERO))
		ok("обман, ядро летит: %s" % near_, has(ev, "feint") == int(not near_), [has(ev, "feint"), has(ev, "idle"), p.grab_cd])
	# перехват нарочно трудный: поздно, и курсор точно на ядре
	for q: Array in [[1, 5, 0, true], [1, 9, 0, false], [2, 9, 0, false], [1, 3, 400, false], [3, 2, 0, true], [3, 7, 0, false]]:
		s = make()
		p = s.players[0]
		shot(s, q[0], q[1])
		ev = go(s, 12, Vector2i.ZERO, 0, q[2], 1)
		ok("перехват: сила %d, нажал за %d тиков, курсор мимо на %d" % [q[0], q[1], q[2]], (p.precisions == 1) == q[3], [p.precisions, p.hp, p.guards])
	s = make()
	p = s.players[0]
	shot(s, 1, 25, Q)
	go(s, 40, Vector2i.ZERO, 0, 0, 1)
	ok("сбоку блок не держит", p.core < 0 and p.guards == 0 and p.hp == s.rules.hp - 1, [p.core, p.hp])
	s = make()
	p = s.players[0]
	go(s, int(s.rules.grab) + 2, Vector2i.ZERO, 0, 0, 1)
	ok("вечно держать нельзя: стойка сама опускается", p.grab == 0 and p.grab_cd > 0, [p.grab, p.grab_cd])
	stand = false
	s = make()
	p = s.players[0]
	go(s, 2, Vector2i.ZERO, 0, 0, 1)
	ok("короткое нажатие даёт весь миг перехвата", p.grab > 0, p.grab)
	go(s, int(s.rules.precision_ticks) + 1)
	ok("и только потом опускается", p.grab == 0 and p.open == 0, [p.grab, p.open])
	# сила удара и урон
	for q: Array in [[1, 1], [2, 3], [3, 5]]:       # открытый: сильный на одно больнее, смертельный в полную силу, лёгкий как был
		s = make()
		p = s.players[0]
		p.gap = 60
		shot(s, q[0], 3)
		go(s, 8)
		ok("по открытому удар силы %d снимает %d" % q, p.hp == s.rules.hp - q[1] and p.gap == 0, [p.hp, p.gap])
		ok("разгон замаха дал только лёгкий: сила %d" % q[0], (s.players[1].heated > 0) == (q[0] == 1), s.players[1].heated)
	for q: Array in [[1, 1], [2, 2], [3, 3]]:
		s = make()
		p = s.players[0]
		shot(s, q[0], 3)
		go(s, 8)
		ok("удар силы %d снимает %d" % q, p.hp == s.rules.hp - q[1], p.hp)
	s = make()
	p = s.players[0]
	var when := [0, 0]
	for t in 170:
		for e: Dictionary in go(s, 1, Vector2i.ZERO, 1, 0):
			if e.e == "ripe": when[e.power - 2] = t + 1
	ok("замах: сильный меньше чем за секунду, смертельный за две с лишним, и о каждом слышно", when[0] >= 48 and when[0] <= 62 and when[1] >= 130 and when[1] <= 160, when)
	s = make()
	p = s.players[0]
	p.hp = int(s.rules.hp)
	shot(s, 3, 3)
	ev = go(s, 8, Vector2i(0, 100), 0, -1, 0, 0, 1)
	ok("рывок спасает и от смертельного", p.hp == int(s.rules.hp), p.hp)
	var held := []
	for lv in [2, 3]:                                   # промах: смертельный держит на цепи дольше
		s = make()
		p = s.players[0]
		s._hold(p, s.cores[0])
		s.cores[0].heat = s.rules.steps[lv - 1]
		s._throw(p, false)
		var n := 0
		for t in 260:
			go(s, 1)
			n += int(p.tied > 0)
		held.append(n)
	s = make()                                          # усталость: после промаха смертельным второй такой сразу не накопить
	p = s.players[0]
	s._hold(p, s.cores[0])
	s.cores[0].heat = s.rules.steps[2]
	s._throw(p, false)
	ev = go(s, 130)
	ok("промахнулся смертельным - не отдышался", p.tired > 0 and ev.any(func(e: Dictionary) -> bool: return e.e == "whiff" and e.tired), p.tired)
	while p.tied > 0 or s.cores[0].state != Weight.HOME: go(s, 1)
	var short := p.tired
	go(s, short - 5, Vector2i.ZERO, 1, 0)
	ok("пока не отдышался, копится только сильный", s.level(s.cores[0].heat) == 2 and short > 60, [s.cores[0].heat, short])
	go(s, 170, Vector2i.ZERO, 1, 0)
	ok("отдышался - смертельный снова есть", s.level(s.cores[0].heat) == 3 or p.core < 0, s.cores[0].heat)
	s = make()
	p = s.players[0]
	s._hold(p, s.cores[0])
	s.cores[0].heat = s.rules.steps[1]
	s._throw(p, false)
	go(s, 130)
	ok("промах сильным не утомляет", p.tired == 0 and p.whiffs == 1, [p.tired, p.whiffs])
	ok("промах держит на цепи: сильный коротко, смертельный вдвое дольше", held[0] >= 40 and held[1] >= held[0] * 3 / 2, held)
	big()
	extras()

## Большое поле: одна горячая плита на всех и финал двоих.
func big() -> void:
	var s := Weight.new({"desktop": true, "big": 2, "items": false, "seed": 5})
	var most := 0
	var first := 0
	while s.tick < 70 * 60:
		s.step(range(8).map(func(_i: int) -> Array: return Weight.NONE))
		var on: int = s.forges.keys().filter(func(i: int) -> bool: return s.can_mend(i)).size()
		most = maxi(most, on)
		if on > 0 and first == 0: first = s.tick
	ok("ремонтная плита горит одна и не раньше 55-й секунды", most == 1 and first >= 55 * 60 and first < 58 * 60, [most, first])
	for i in range(2, 8):
		s.players[i].alive = false
		s.players[i].place = 8 - i + 2
	s.players[0].hp = 3
	s.players[1].hp = 1
	var ev := go(s, 1)
	ok("остались двое: здоровье у каждого своё, у обоих передышка", s.duel > 0 and s.players[0].hp == 3 and s.players[1].hp == 1 and s.players[0].safe >= 230 and s.players[1].safe >= 230, [s.duel, s.players[0].hp, s.players[1].hp, s.players[0].safe])
	ok("чужая горячая плита погасла", s.forges.keys().all(func(i: int) -> bool: return not s.can_mend(i)))
	go(s, 200, Vector2i.ZERO, 1, 0)
	ok("в передышку замах не копится", s.level(s.cores[0].heat) < 2, s.cores[0].heat)
	s.cells[s.HUB] = Weight.FREE
	ev = go(s, 200)
	ok("через шесть секунд плита загорается в самом центре, одна", ev.any(func(e: Dictionary) -> bool: return e.e == "plate") and s.can_mend(s.HUB), s.plate)

## Ловушка ждёт шага, ремонтная плита чинит и остывает.
func extras() -> void:
	var s := make({"arena": 2})
	var p := s.players[0]
	var here := s.cell(p.x, p.y)
	s.grates = {here: 0, here + 1: 0, here + 9: 0}
	s.woken = {}
	go(s, 30, Vector2i(0, 0))
	ok("наступил - проснулась вся полоса, а дальняя спит", s.woken.has(here) and s.woken.has(here + 1) and not s.woken.has(here + 9), s.woken)
	ok("пока краснеет, не бьёт", p.hp == s.rules.hp and s.vent(here).x == 1, [p.hp, s.vent(here)])
	go(s, 30)
	ok("не сошёл - минус два", p.hp == s.rules.hp - 2, p.hp)
	s = make({"arena": 2})
	p = s.players[0]
	here = s.cell(p.x, p.y)
	s.grates = {here: 0}
	s.woken = {}
	go(s, 1)
	go(s, 80, Vector2i(100, 0))
	ok("сошёл - цел", p.hp == s.rules.hp, p.hp)
	s = make()
	p = s.players[0]
	here = s.cell(p.x, p.y)
	s.forges = {here: 0}
	go(s, 120)
	ok("целому плита не нужна", s.can_mend(here) and p.mend == 0)
	p.hp = 3
	var ev := go(s, int(s.rules.mend[0]) + 1)
	ok("постоял на плите - два деления назад", p.hp == 5 and has(ev, "mended") == 1, p.hp)
	ok("плита остывает", not s.can_mend(here))
	go(s, 200)
	ok("холодная не чинит", p.hp == 5, p.hp)
	s.forges = {here: 0}
	go(s, 40)
	shot(s, 1, 2)
	go(s, 8)
	ok("удар сбивает починку", p.hp == 4 and p.mend < 40, [p.hp, p.mend])

## Состояние боя целиком, кроме словарей с узлами: для сравнения двух прогонов.
func mark(s: Weight) -> int:
	return hash([s.tick, s.cells, s.dice, s.players.map(func(p: Weight.Player) -> Array: return [p.x, p.y, p.hp, p.face, p.place, p.dash_cd, p.grab_cd]), s.cores.map(func(c: Weight.Core) -> Array: return [c.x, c.y, c.state, c.heat, c.by])])

func fight(seed_: int, big: int, most := 331 * 60) -> Array:
	var s := Weight.new({"desktop": true, "big": big, "seed": seed_, "arena": seed_ % 5})
	var b := range(s.PLAYERS).map(func(i: int) -> WeightBot: return WeightBot.new(i, seed_ * 31 + i, 0.7))
	var worst := 0
	while not s.over and s.tick < most:
		s.step(b.map(func(q: WeightBot) -> Array: return q.think(s)))
		for p: Weight.Player in s.players:
			if p.alive and s.solid(s.at(p.x / Weight.U, p.y / Weight.U)): worst += 1
	return [mark(s), s.tick, worst, s.over, s.players.map(func(p: Weight.Player) -> int: return p.place)]

func rest() -> void:
	# время вышло
	for hp: Array in [[3, 2, 2, 1], [2, 2, 1, 1], [1, 1, 1, 1]]:
		var s := make({"press": [900, 901, 902, 903], "limit": 1})
		for i in 4: s.players[i].hp = hp[i]
		go(s, 70)
		var got := s.players.map(func(p: Weight.Player) -> int: return p.place)
		var want: Array = {3: [1, 2, 2, 4], 2: [2, 2, 3, 3], 1: [2, 2, 2, 2]}[hp[0]]
		ok("время вышло, здоровье %s: места %s" % [hp, want], got == want and s.over and s.winner == (0 if hp[0] == 3 else -1), [got, s.winner])
	for big in [0, 2]:
		var a := fight(11 + big, big, 40 * 60)
		var b := fight(11 + big, big, 40 * 60)
		ok("одинаковый ввод - одинаковый бой, %s" % ("восемь" if big else "четверо"), a[0] == b[0] and a[1] == b[1], [a, b])
		a = fight(11 + big, big)
		ok("бой кончается, в столбах никого, места без дыр", a[3] and a[2] == 0 and a[4].count(1) <= 1 and a[4].min() >= 1, a)
	var s := Weight.new({"seed": 5})
	ok("телефон живёт по старым правилам", not s.pc and int(s.rules.walk) == 310 and not s.rules.has("buffer"))
	var r := Ring.new({"seed": 5})
	ok("«Выбей с арены» тоже", not r.pc and not r.rules.has("buffer"), r.pc)
