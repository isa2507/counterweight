extends SceneTree
## Сверка подсветки и реального попадания по неподвижным бойцам.
## godot --headless -s tests/weight_aim.gd
const STAY := [Weight.NONE, Weight.NONE, Weight.NONE, Weight.NONE]
var failed := 0

func _place(s: Weight, id: int, x: float, y := 4.5) -> void:
	var p := s.players[id]
	p.x = roundi(x * Weight.U)
	p.y = roundi(y * Weight.U)

func _field() -> Weight:
	var s := Weight.new({"blocks": false, "duel": false, "gate": 0, "chest": 0, "items": false})
	_place(s, 0, 3.5)
	_place(s, 1, 4.5)
	_place(s, 2, 6.5)
	var owner := s.players[0]
	s._hold(owner, s.cores[0])
	owner.down = true
	owner.aim = 0
	s.cores[0].wound = s.rules.wind
	return s

func _aim(s: Weight, only := -1) -> int:
	var p := s.players[0]
	var way := s.lane(p, p.way(), s.level(s.cores[0].heat))
	return WeightView.aim_target(s, p, way, s.level(s.cores[0].heat), only)

func _actual(s: Weight) -> int:
	for t in 200:
		s.step(STAY)
		for e: Dictionary in s.events:
			if e.e == "hit" or e.e == "block": return e.p
		if s.cores[0].state == Weight.LIE: break
	return -1

func _check(s: Weight, name: String, expected: int) -> void:
	var predicted := _aim(s)
	var hit := _actual(s)
	if predicted != expected or hit != expected:
		failed += 1
		printerr(name, "  ожидался ", expected, ", прицел ", predicted, ", попадание ", hit)
	else: print("OK  ", name)

func _init() -> void:
	var s := _field()
	if _aim(s, 1) != 1 or _aim(s, 2) != 2:
		failed += 1
		printerr("Пропало предупреждение о чужом прицеле")
	_check(s, "Две цели на одной прямой", 1)
	s = _field()
	_place(s, 2, 4.5)
	_place(s, 1, 6.5)
	_check(s, "Номера бойцов поменялись", 2)
	s = _field()
	s.players[1].shield = true
	_check(s, "Щит останавливает ядро", 1)
	s = _field()
	s.players[1].safe = 100
	_check(s, "Неуязвимый пропускает удар", 2)
	s = _field()
	s.players[1].safe = 15
	_check(s, "Неуязвимость закончится в момент пересечения", 1)
	s = _field()
	s.players[1].alive = false
	_check(s, "Выбывший пропускает удар", 2)
	s = _field()
	_place(s, 1, 4.70, 5.13)
	_place(s, 2, 5.00, 4.46)
	_check(s, "Важна первая точка касания, а не центр", 2)
	s = _field()
	_place(s, 1, 5.5)
	s.cells[4 * s.W + 4] = Weight.IRON
	_check(s, "Кованый ящик держит слабый удар", -1)
	for immune in [0, 58]:
		s = _field()
		_place(s, 1, 2.5)
		_place(s, 2, 1.5)
		s.cells[4 * s.W + 5] = Weight.POST
		s.players[1].safe = immune
		_check(s, "Отскок от тумбы, защита %d тиков" % immune, 2 if immune > 0 else 1)
	s = _field()
	s.cores[0].wound = 0
	s.players[1].safe = 33
	_check(s, "До конца замаха истекает часть защиты", 1)
	for trait_ in [-1, Weight.CHAIN]:
		s = _field()
		_place(s, 0, 3.9)
		_place(s, 1, 3.0)
		_place(s, 2, 12.0)
		s.players[1].safe = 54
		s.players[0].forge = trait_
		s.players[0].charge = 3
		s.players[0].up[Weight.CHAIN] = 3
		s.cores[0].heat = s.rules.steps[1]      # рикошетит только раскрученное ядро
		s.cells[4 * s.W + 5] = Weight.PILLAR
		s.cells[4 * s.W + 1] = Weight.PILLAR
		_check(s, "Второй рикошет доступен только перекованной цепи (%d)" % trait_, 1 if trait_ == Weight.CHAIN else -1)
	s = _field()
	s.players[0].forge = Weight.HEAT
	s.cores[0].heat = s.rules.steps[1]
	_place(s, 1, 6.40)
	_place(s, 2, 10.00)
	var start_box := 4 * s.W + 5
	var end_box := 4 * s.W + 7
	s.cells[start_box] = Weight.CRATE
	s.cells[end_box] = Weight.CRATE
	var way := s.lane(s.players[0], 0, 2)
	var target := WeightView.aim_target(s, s.players[0], way, 2)
	var hit := _actual(s)
	var bursts := s.events.filter(func(e): return e.e == "burst")
	var point: Vector2 = way.pts[-1]
	var eye := WeightView.new()
	eye.sim = s
	if target != 1 or hit != 1 or bursts.size() != 1 or point.distance_to(Vector2(bursts[0].x, bursts[0].y)) > 1 or not eye._along(way.pts, start_box) or eye._along(way.pts, end_box):
		failed += 1
		printerr("Взрыв после пробития ящика оказался не в точке контакта")
	else: print("OK  Взрыв при первом контакте, на линии отмечен только ближний ящик")
	s = _field()
	var owner := s.players[0]
	var c := s.cores[0]
	s._cancel(owner)
	owner.down = false
	owner.up[Weight.CHAIN] = 3
	c.x = 76000
	c.y = 45000
	s._land(c)
	s.cells[4 * s.W + 5] = Weight.PILLAR
	var targets := s.yank_targets(c)
	var actual: Array[int] = []
	for t in 45:
		s.step([[0, 0, int(t == 0), -1, 0, 0, 0], Weight.NONE, Weight.NONE, Weight.NONE])
		for e: Dictionary in s.events:
			if e.e == "hit" and e.how == "back": actual.append(e.p)
	if targets != [2, 1] or actual != targets:
		failed += 1
		printerr("Возврат мимо двух целей ", targets, " / ", actual)
	else: print("OK  Ручной возврат задел обе отмеченные цели за укрытием")
	print("ИТОГ: всё прошло" if failed == 0 else "ИТОГ: ошибок %d" % failed)
	print("Ошибок в прицеле: ", failed)
	quit(1 if failed > 0 else 0)
