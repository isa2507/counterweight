extends SceneTree
## Godot 4.8, запуск из project через godot --headless -s tests/weight_counter.gd
const IDLE := [Weight.NONE, Weight.NONE, Weight.NONE, Weight.NONE]
var failed := 0

func check(label: String, value: bool) -> void:
	if not value: failed += 1
	print("OK  " if value else "FAIL  ", label)

func lane(power: int, move_y: int, offset := 0, safe := 0, enabled := true) -> Weight:
	var s := Weight.new({"blocks": false, "items": false, "chest": 0, "gate": 0, "counter": 60 if enabled else 0})      # в игре правило выключено, код держим в порядке
	var p := s.players[0]
	var foe := s.players[1]
	var c := s.cores[1]
	p.x = 80000
	p.y = 45000 + offset
	p.safe = safe
	foe.x = p.x - Weight.per(s.rules.fly[power - 1]) * 36
	foe.y = 45000
	s._hold(foe, c)
	c.heat = s.rules.steps[power - 1]
	c.wound = s.rules.wind
	foe.down = true
	foe.aim = 0
	var n := 0
	for t in 36:
		s.step(IDLE if t < 18 else [[0, move_y, 0, -1, 0, 0], Weight.NONE, Weight.NONE, Weight.NONE])
		for e in s.events:
			if e.e == "sidestep" and e.p == 0 and e.q == 1: n += 1
	check("Событие и заряд согласованы, сила %d" % power, n == int(s.cores[0].warm > 0))
	return s

func duel(t: int, interval := 12) -> Weight:
	var s := Weight.new({"blocks": false, "items": false, "chest": 0, "gate": 0, "duel_step": interval})
	s.tick = t * Weight.TPS - 1
	s.players[2].alive = false
	s.players[3].alive = false
	s.step(IDLE)
	return s

func _init() -> void:
	for power in [2, 3]:
		var s := lane(power, 100 if power == 2 else -100)
		var c := s.cores[0]
		check("Шаг за 18 тиков, сила %d" % power, s.players[0].hp == 3 and c.warm == s.rules.counter and c.warm_lv == 2 and s.cores[1].dodged)
		if power == 2:
			s.step([[0, 0, 1, 0, 0, 0], Weight.NONE, Weight.NONE, Weight.NONE])
			check("Один заряд на ответ", c.state == Weight.HOLD and s.level(c.heat) == 2 and c.warm == 0)
		else:
			for t in s.rules.counter: s.step(IDLE)
			check("Окно ответа истекло", c.warm == 0)
	var z := lane(2, 0)
	check("Бездействие на линии", z.players[0].hp == 1 and z.cores[0].warm == 0)
	z = lane(2, 0, 9100)
	check("Безопасный пролёт рядом", z.players[0].hp == 3 and z.cores[0].warm == 0)
	z = lane(2, 100, 0, 90)
	check("Неуязвимость исключает бонус", z.cores[0].warm == 0)
	z = lane(1, 100)
	check("Слабый бросок", z.players[0].hp == 3 and z.cores[0].warm == 0)
	z = lane(3, 100, 0, 0, false)
	check("Правило можно отключить", z.cores[0].warm == 0)
	z = duel(60)
	check("Ранняя дуэль", z.rules.press == [72, 84, 96, 108])
	var warnings: Array[int] = []
	while z.tick < 109 * Weight.TPS:
		z.step(IDLE)
		for e in z.events:
			if e.e == "warn": warnings.append(z.tick / Weight.TPS)
	check("Четыре предупреждения, последние борта сошлись", warnings == [69, 81, 93, 105] and z.final())
	check("Плановое сужение не отложено", duel(94).rules.press == [100, 112, 124, 136])
	check("Новый бой сохраняет штатное расписание", duel(60, 0).rules.press == [100, 120, 140, 160])
	print("Ошибок: ", failed)
	quit(1 if failed > 0 else 0)
