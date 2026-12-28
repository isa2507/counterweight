extends SceneTree
## Проверка правил: godot --headless -s tests/rules.gd
var fails := 0
const NONE := Vector3i.ZERO

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok: fails += 1

## Пустое поле 13x11 без стен и ям, игроки убраны по углам.
func blank() -> Sim:
	var s := Sim.new()
	for i in s.grid.size(): s.grid[i] = Sim.FLOOR
	var corners := [Vector2i(0, 0), Vector2i(12, 0), Vector2i(0, 10), Vector2i(12, 10)]
	for i in 4: put(s, i, corners[i])
	return s

func put(s: Sim, i: int, c: Vector2i) -> void:
	s.players[i].x = c.x * Sim.U
	s.players[i].y = c.y * Sim.U

func wall(s: Sim, c: Vector2i, v := Sim.WALL) -> void:
	s.grid[c.y * Sim.W + c.x] = v

func drop(s: Sim, owner: int, c: Vector2i, fuse := 1) -> Sim.Device:
	var d := Sim.Device.new()
	d.id = s.next_id; s.next_id += 1
	d.owner = owner; d.c = c; d.fuse = fuse
	s.devices.append(d); s.players[owner].devices += 1
	return d

func run(s: Sim, n: int, inp := {}) -> Array:
	var ev := []
	for t in n:
		var a := []
		for i in 4: a.append(inp.get(i, NONE))
		s.step(a)
		ev.append_array(s.events.duplicate())
	return ev

func kinds(ev: Array, k: String) -> int:
	return ev.filter(func(e): return e.e == k).size()

func _init() -> void:
	# Симметрия арены и стартов
	var s := Sim.new()
	var sym := true
	for y in Sim.H:
		for x in Sim.W:
			var v := s.at(Vector2i(x, y))
			if v != s.at(Vector2i(Sim.W - 1 - x, y)) or v != s.at(Vector2i(x, Sim.H - 1 - y)): sym = false
	check("арена симметрична, четыре старта", sym and s.players.size() == 4)

	# Правило выноса: с любой дистанции прилетаешь на 4-ю клетку
	var ok := true
	for k in [1, 2, 3]:
		s = blank(); put(s, 1, Vector2i(5 + k, 5)); drop(s, 0, Vector2i(5, 5)); run(s, 30)
		if s.players[1].cell() != Vector2i(9, 5): ok = false
	check("волна выносит на 4-ю клетку с дистанции 1, 2, 3", ok)
	s = blank(); put(s, 1, Vector2i(9, 5)); drop(s, 0, Vector2i(5, 5)); run(s, 30)
	check("4-я клетка вне зоны удара", s.players[1].cell() == Vector2i(9, 5) and s.players[1].last_by == -1)
	s = blank(); put(s, 1, Vector2i(6, 6)); drop(s, 0, Vector2i(5, 5)); run(s, 30)
	check("по диагонали не бьёт", s.players[1].cell() == Vector2i(6, 6))

	# Стена
	s = blank(); put(s, 1, Vector2i(6, 5)); wall(s, Vector2i(8, 5)); drop(s, 0, Vector2i(5, 5))
	var ev := run(s, 12)
	check("удар о стену: остановка и оглушение", s.players[1].cell() == Vector2i(7, 5) and s.players[1].state == Sim.STUNNED and kinds(ev, "slam") == 1)
	var x0 := s.players[1].x
	run(s, 5, {1: Vector3i(-100, 0, 1)})
	check("оглушённый не ходит и не ставит", s.players[1].x == x0 and s.devices.is_empty())
	run(s, 25)
	check("оглушение проходит", s.players[1].state == Sim.WALK)
	s = blank(); put(s, 1, Vector2i(7, 5)); wall(s, Vector2i(6, 5)); drop(s, 0, Vector2i(5, 5)); run(s, 20)
	check("за стеной безопасно", s.players[1].last_by == -1)

	# Пропасть
	s = blank(); put(s, 1, Vector2i(6, 5)); wall(s, Vector2i(9, 5), Sim.VOID); drop(s, 0, Vector2i(5, 5)); run(s, 30)
	check("приземление в яму выбивает, выбивание засчитано", s.players[1].state == Sim.OUT and s.players[0].kills == 1 and s.players[1].place == 4)
	s = blank(); put(s, 1, Vector2i(6, 5)); wall(s, Vector2i(7, 5), Sim.VOID); wall(s, Vector2i(8, 5), Sim.VOID); drop(s, 0, Vector2i(5, 5)); run(s, 30)
	check("над ямой можно пролететь", s.players[1].state == Sim.WALK and s.players[1].cell() == Vector2i(9, 5))
	s = blank(); put(s, 1, Vector2i(11, 5)); drop(s, 0, Vector2i(10, 5)); run(s, 30)
	check("вылет за край выбивает", s.players[1].state == Sim.OUT)
	s = blank(); put(s, 1, Vector2i(5, 5)); wall(s, Vector2i(6, 5), Sim.VOID); run(s, 40, {1: Vector3i(100, 0, 0)})
	check("сам в яму не зайдёшь", s.players[1].cell() == Vector2i(5, 5))

	# Прыжок на своём устройстве
	s = blank(); put(s, 1, Vector2i(5, 5)); s.players[1].face = 3; drop(s, 1, Vector2i(5, 5)); run(s, 30)
	check("со своего устройства бросает по взгляду", s.players[1].cell() == Vector2i(5, 1))

	# Цепочка
	s = blank(); drop(s, 0, Vector2i(3, 5)); drop(s, 1, Vector2i(6, 5), 500); put(s, 2, Vector2i(6, 7)); run(s, 30)
	check("цепная реакция", s.devices.is_empty() and s.players[2].last_by == 1 and s.players[2].cell() == Vector2i(6, 9))

	# Установка
	s = blank(); put(s, 0, Vector2i(3, 3))
	run(s, 1, {0: Vector3i(0, 0, 1)}); run(s, 1, {0: Vector3i(0, 0, 1)})
	check("в одну клетку два устройства не поставить", s.devices.size() == 1)
	run(s, 20, {0: Vector3i(100, 0, 0)})
	check("со своего устройства можно сойти", s.players[0].cell().x >= 5)
	run(s, 20, {0: Vector3i(-100, 0, 0)})
	check("обратно устройство не пускает", s.players[0].cell() == Vector2i(4, 3))
	run(s, 1, {0: Vector3i(0, 0, 1)}); run(s, 7, {0: Vector3i(100, 0, 0)}); run(s, 1, {0: Vector3i(0, 0, 1)})
	check("не больше двух устройств", s.devices.size() == 2 and s.players[0].devices == 2)
	run(s, 80)
	check("после разряда заряды вернулись", s.players[0].devices == 0)

	# Поворот в проход с промахом
	s = blank()
	for x in Sim.W:
		if x != 6: wall(s, Vector2i(x, 4))
	put(s, 0, Vector2i(6, 5)); s.players[0].x += 400
	run(s, 15, {0: Vector3i(0, -100, 0)})
	check("помощь на повороте: недоход", s.players[0].cell().y <= 4)
	s = blank()
	for x in Sim.W:
		if x != 6: wall(s, Vector2i(x, 4))
	put(s, 0, Vector2i(5, 5)); s.players[0].x += 300
	run(s, 20, {0: Vector3i(0, -100, 0)})
	check("помощь на повороте: проход рядом", s.players[0].cell().y <= 4)

	# Осыпание и конец
	s = Sim.new(); ev = run(s, Sim.CRUMBLE_START + 60 * 40 + 1000)
	check("арена осыпается, матч всегда заканчивается", s.over)
	check("одновременное падение - ничья", s.winner == -1 and s.players.all(func(p): return p.place == 1))

	s = blank(); s.players[2].state = Sim.OUT; s.players[3].state = Sim.OUT; s.players[1].kills = 1
	for c in [Vector2i(0, 0), Vector2i(12, 0)]: wall(s, c, Sim.VOID)
	run(s, 1)
	check("упали вместе - победа по выбиваниям", s.over and s.winner == 1 and s.players[0].place == 2)

	# Детерминизм и границы
	var h := []
	var bounds := true
	for r in 2:
		var g := RandomNumberGenerator.new(); g.seed = 7
		s = Sim.new()
		var hh := 0
		for t in 4000:
			var a := []
			for i in 4: a.append(Vector3i(g.randi_range(-100, 100), g.randi_range(-100, 100), int(g.randf() < 0.05)))
			s.step(a)
			hh = hash([hh, s.state_hash()])
			for p in s.players:
				if p.state == Sim.WALK and s.at(p.cell()) != Sim.FLOOR: bounds = false
				if p.state == Sim.WALK and p.x % Sim.U != 0 and p.y % Sim.U != 0: bounds = false
		h.append(hh)
	check("одинаковый ввод - одинаковый матч", h[0] == h[1])
	check("случайный ввод не выводит за пол и линии", bounds)
	print("ИТОГ: ", "всё прошло" if fails == 0 else "провалов %d" % fails)
	quit(1 if fails else 0)
