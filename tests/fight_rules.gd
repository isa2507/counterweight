extends SceneTree
## Проверка новой боевой системы: godot --headless -s tests/fight_rules.gd
var fails := 0
const NONE := Vector3i.ZERO
const EMPTY := ["S.....", "......", "......", "......", "......"]

func check(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + name)
	if not ok: fails += 1

func blank(change := {}) -> Fight:
	return Fight.new(0, EMPTY, change)

func put(s: Fight, i: int, c: Vector2i) -> void:
	s.players[i].x = c.x * Fight.U
	s.players[i].y = c.y * Fight.U

func cell(s: Fight, c: Vector2i, v: int) -> void:
	s.grid[c.y * Fight.W + c.x] = v

func coil(s: Fight, owner: int, c: Vector2i, fuse := 1, force := 0) -> void:
	var d := Fight.Device.new()
	d.id = s.next_id; s.next_id += 1
	d.owner = owner; d.c = c; d.fuse = fuse; d.force = force
	s.devices.append(d); s.players[owner].devices += 1

func run(s: Fight, n: int, inp := {}) -> Array:
	var ev := []
	for t in n:
		var a := []
		for i in 4: a.append(inp.get(i, NONE))
		s.step(a)
		ev.append_array(s.events.duplicate(true))
	return ev

func of(ev: Array, k: String) -> Array:
	return ev.filter(func(e): return e.e == k)

func _init() -> void:
	var s := Fight.new(3)
	var sym := true
	for y in Fight.H:
		for x in Fight.W:
			var c := Vector2i(x, y)
			for m in [Vector2i(Fight.W - 1 - x, y), Vector2i(x, Fight.H - 1 - y)]:
				if s.at(c) != s.at(m) or s.loot.get(c, -1) != s.loot.get(m, -1): sym = false
	check("поле и содержимое ящиков симметричны", sym and s.loot.size() == 16)
	check("в другом матче усиления лежат иначе", Fight.new(4).loot != s.loot)

	# Дальность волны и сила броска - разные вещи
	var got := []
	for k in [1, 2, 3, 4]:
		s = blank(); put(s, 1, Vector2i(3 + k, 5)); coil(s, 0, Vector2i(3, 5)); run(s, 40)
		got.append(s.players[1].cell().x - 3 - k)
	check("чем ближе к катушке, тем дальше бросок: %s" % str(got), got == [5, 3, 1, 0])
	got = []
	for k in [1, 2, 3, 4]:
		s = blank(); put(s, 1, Vector2i(3 + k, 5)); coil(s, 0, Vector2i(3, 5), 1, 1); run(s, 40)
		got.append(s.players[1].cell().x - 3 - k)
	check("усиление силы удлиняет бросок, но не волну: %s" % str(got), got == [6, 4, 2, 0])

	var ok := true
	for d in 4:
		s = blank(); put(s, 1, Vector2i(5, 4) + Fight.DIRS[d] * 2); coil(s, 0, Vector2i(5, 4)); run(s, 40)
		if s.players[1].cell() != Vector2i(5, 4) + Fight.DIRS[d] * 5 and d % 2 == 0: ok = false
		if s.players[1].face != d: ok = false
	check("направление зависит от стороны, с которой задело", ok)

	s = blank(); put(s, 0, Vector2i(4, 5)); coil(s, 0, Vector2i(3, 5)); run(s, 40)
	check("своя катушка действует на владельца", s.players[0].cell() == Vector2i(9, 5))
	s = blank(); put(s, 1, Vector2i(5, 5)); s.players[1].face = 2; coil(s, 1, Vector2i(5, 5)); run(s, 40)
	check("с самой катушки бросает по взгляду", s.players[1].cell() == Vector2i(0, 5))

	# Край
	s = blank(); put(s, 1, Vector2i(9, 5)); coil(s, 0, Vector2i(8, 5))
	var ev := run(s, 40)
	check("выбивание за край засчитано", s.players[1].state == Fight.OUT and s.players[0].kills == 1 and of(ev, "push")[0].lethal)

	# Ящики
	s = blank(); cell(s, Vector2i(5, 5), Fight.CRATE); s.loot[Vector2i(5, 5)] = Fight.FORCE
	put(s, 1, Vector2i(6, 5)); coil(s, 0, Vector2i(3, 5)); ev = run(s, 10)
	check("ящик разрушен, открыл проход и закрыл собой соседа", s.walkable(Vector2i(5, 5)) and s.players[1].cell() == Vector2i(6, 5) and s.items.get(Vector2i(5, 5), -1) == Fight.FORCE)
	run(s, 20, {1: Vector3i(-100, 0, 0)})
	check("усиление подбирается", s.items.is_empty() and s.power(s.players[1]) == 1)
	s = blank(); cell(s, Vector2i(7, 5), Fight.CRATE); put(s, 1, Vector2i(5, 5)); coil(s, 0, Vector2i(4, 5)); ev = run(s, 20)
	check("удар телом ломает ящик и оглушает", s.at(Vector2i(7, 5)) == Fight.FLOOR and s.players[1].cell() == Vector2i(6, 5) and s.players[1].state == Fight.STUNNED)

	# Пределы усилений
	s = blank(); put(s, 0, Vector2i(3, 5))
	for i in 6:
		for kind in 3:
			s.items[Vector2i(3, 5)] = kind; run(s, 1)
	check("усиления упираются в предел", s.pace(s.players[0]) == 169 and s.coils(s.players[0]) == 3 and s.power(s.players[0]) == 1)

	# Цепочки
	s = blank(); put(s, 1, Vector2i(4, 5)); coil(s, 0, Vector2i(3, 5), 1); coil(s, 2, Vector2i(8, 2), 5); ev = run(s, 40)
	var pushes := of(ev, "push")
	check("летящего подхватывает вторая волна", pushes.size() == 2 and pushes[1].chain == 2 and pushes[1].d == 1 and s.players[1].last_by == 2)
	s = blank(); put(s, 2, Vector2i(6, 7)); coil(s, 0, Vector2i(3, 5)); coil(s, 1, Vector2i(6, 5), 500); ev = run(s, 40)
	check("волна поджигает чужую катушку", s.devices.is_empty() and of(ev, "boom")[1].chained and s.players[2].last_by == 1)

	# Передача импульса
	s = blank(); put(s, 1, Vector2i(5, 5)); put(s, 2, Vector2i(8, 5)); coil(s, 0, Vector2i(4, 5)); ev = run(s, 60)
	check("летящий останавливается перед соперником, тот улетает на остаток", s.players[1].cell() == Vector2i(7, 5) and s.players[2].cell() == Vector2i(10, 5) and s.players[2].last_by == 0)
	s = blank({"relay": false}); put(s, 1, Vector2i(5, 5)); put(s, 2, Vector2i(8, 5)); coil(s, 0, Vector2i(4, 5)); run(s, 60)
	check("передача импульса отключается", s.players[1].cell() == Vector2i(10, 5) and s.players[2].cell() == Vector2i(8, 5))

	# Разгон волны
	s = blank(); coil(s, 0, Vector2i(6, 5)); ev = []
	var at := {}
	for t in 12:
		run(s, 1)
		for e in s.events:
			if e.e == "zap" and e.d == 0: at[e.k] = s.tick
	check("волна разгоняется: %s" % str(at), at[2] - at[1] > at[3] - at[2])

	# Конец, детерминизм, границы
	s = Fight.new(1); run(s, Fight.CRUMBLE_START + 60 * 40 + 1000)
	check("арена осыпается, матч всегда заканчивается", s.over)
	var h := []
	var inside := true
	for r in 2:
		var g := RandomNumberGenerator.new(); g.seed = 7
		s = Fight.new(5)
		var hh := 0
		for t in 4000:
			var a := []
			for i in 4: a.append(Vector3i(g.randi_range(-100, 100), g.randi_range(-100, 100), int(g.randf() < 0.05)))
			s.step(a)
			hh = hash([hh, s.state_hash()])
			for p in s.players:
				if p.state == Fight.WALK and s.at(p.cell()) != Fight.FLOOR: inside = false
				if p.state == Fight.WALK and p.x % Fight.U != 0 and p.y % Fight.U != 0: inside = false
		h.append(hh)
	check("одинаковый ввод - одинаковый матч", h[0] == h[1])
	check("случайный ввод не выводит за пол и линии", inside)
	print("ИТОГ: ", "всё прошло" if fails == 0 else "провалов %d" % fails)
	quit(1 if fails else 0)
