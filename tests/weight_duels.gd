extends SceneTree
## Лига дуэлей: звенья, щиты, хозяева, запись и площадки.
## godot --headless -s tests/weight_duels.gd
var bad := 0
func ok(name: String, yes: bool, info: Variant = "") -> void:
	if not yes: bad += 1
	print("  да " if yes else "НЕТ  ", name, "" if yes else "  <- %s" % [info])

func at(taken: int, links: int) -> WeightDuels:
	var d := WeightDuels.new()
	d.taken = taken
	d.links = links
	d.draw_next()
	return d

func _init() -> void:
	seed(7)
	var d := WeightDuels.new()
	ok("новичок: без звеньев, первый щит чугунный, соперник не хозяин", d.links == 0 and d.shield() == 0 and not d.keeper() and d.rival != WeightDuels.KEEPER[0])
	var r := d.result(2, 1)
	ok("победа 2:1 даёт одно звено", d.links == 1 and r.won and r.links == 1 and r.was.links == 0, d.links)
	d.result(2, 0)
	ok("победа 2:0 даёт два", d.links == 3, d.links)
	d.result(1, 2)
	ok("поражение снимает одно", d.links == 2 and d.streak == 0 and d.best == 2, [d.links, d.streak, d.best])
	d.result(1, 1)
	ok("ничья ничего не меняет", d.links == 2 and d.fights == 4 and d.wins == 2)
	d = at(0, 0)
	d.result(0, 2)
	ok("ниже нуля звеньев не бывает", d.links == 0)
	d = at(0, 4)
	r = d.result(2, 0)
	ok("звеньев не больше пяти, дальше выходит хозяин щита в его металле", d.links == 5 and d.keeper() and d.rival == WeightDuels.KEEPER[0] and d.metal() == 0 and not r.fresh, [d.links, d.rival])
	var before := d.skill()
	ok("хозяин сильнее тех, кто был до него", before > WeightDuels.SKILL[0])
	r = d.result(1, 2)
	ok("проиграл хозяину: остаются три звена, щит на месте", d.links == 3 and d.taken == 0 and not d.keeper() and not r.fresh, d.links)
	d = at(0, 5)
	r = d.result(2, 1)
	ok("победил хозяина: щит твой, цепь с нуля", d.taken == 1 and d.links == 0 and r.fresh and r.was.keeper and r.was.shield == 0 and d.shield() == 1)
	ok("хозяин медного щита выходит в меди", at(1, 5).metal() == 1 and at(1, 3).metal() == 0)
	# весь путь одними победами
	d = WeightDuels.new()
	var met := {}
	var places := {}
	var repeats := 0
	var strong := []
	var fights := 0
	while not d.champion() and fights < 200:
		met[d.rival] = true
		places[d.arena] = true
		strong.append(d.skill())
		var was := d.rival
		d.result(2, 1)
		fights += 1
		if d.rival == was: repeats += 1
	ok("до всех щитов 30 побед 2:1 подряд", fights == 30, fights)
	ok("по пути встречаются все восемь соперников и все пять арен", met.size() == 8 and places.size() == 5, [met.keys(), places.keys()])
	ok("два раза подряд один соперник не выходит", repeats == 0, repeats)
	ok("сила соперников не падает от щита к щиту", range(0, 30, 6).all(func(i: int) -> bool: return i == 0 or strong[i] > strong[i - 6]) and strong.max() <= 1.0, strong)
	ok("после всех щитов: чемпион, хозяев больше нет", d.champion() and not d.keeper() and d.shield() == 4 and d.metal() == 0)
	for i in 3: d.result(2, 0)
	ok("чемпион копит защиты золотого щита", d.held == 3 and d.held_best == 3 and d.taken == 5)
	d.result(0, 2)
	ok("поражение прерывает серию, щит остаётся", d.held == 0 and d.held_best == 3 and d.taken == 5)
	for i in 40: d.result(2, 0)
	ok("сила соперников чемпиона растёт, но не выше предела", d.skill() == 1.0, d.skill())
	# запись
	var l := WeightLadder.new()
	l.keep = false
	l.duels = d
	d.held = 4
	var twin := WeightLadder.new()
	twin.keep = false
	ok("запись лиги переезжает внутри записи лестницы", twin.unpack(l.pack()) and twin.duels.pack() == d.pack(), [twin.duels.pack(), d.pack()])
	var old := WeightLadder.new()
	old.keep = false
	ok("старая запись без дуэлей читается", old.unpack('{"points":288,"rank":4}') and old.duels.taken == 0 and old.duels.fights == 0 and old.rank == 4)
	for junk: String in ['[9,9,99,99,-5,900,77,-1,55,1e300,0,0]', '["a",null,{},[],true,"3",-1,2,3,4,5,6]', '[1,2,3]', '{}', '"x"', 'null', '[-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1]']:
		var z := WeightLadder.new()
		z.keep = false
		z.unpack('{"points":10,"duel_book":%s}' % junk)
		var q := z.duels
		q.result(2, 0)
		ok("испорченная запись не роняет игру: " + junk.left(24), q.taken in range(6) and q.links in range(6) and q.rival in range(8) and q.arena in range(5) and q.wins <= q.fights and q.wins >= 1)
	# площадки
	for arena in 5:
		for map in 2:
			var s := Weight.new({"desktop": true, "duel_mode": true, "seed": 5, "arena": arena, "map": map})
			var even := true
			for y in s.H:
				for x in s.W:
					var i := y * s.W + x
					for j: int in [(s.H - 1 - y) * s.W + s.W - 1 - x, y * s.W + s.W - 1 - x]:
						if s.cells[i] != s.cells[j] or s.grates.get(i, -1) != s.grates.get(j, -1) or s.ice.has(i) != s.ice.has(j): even = false
			var room := true
			for p in s.players:
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var i := (p.y / Weight.U + dy) * s.W + p.x / Weight.U + dx
						if dx * dy == 0 and s.cells[i] != Weight.FREE or s.grates.has(i): room = false
			ok("площадка %d.%d: стороны равны, у бойцов чисто" % [arena, map], even and room and s.map == map and s.loot.is_empty() and s.players.size() == 2, [even, room, s.map])
	var one := Weight.new({"desktop": true, "duel_mode": true, "seed": 5, "arena": 3, "map": 17})
	ok("номер площадки берётся по кругу", one.map == 1, one.map)
	print("ИТОГ лиги дуэлей: ", "всё сошлось" if bad == 0 else "ошибок %d" % bad)
	quit(1 if bad else 0)
