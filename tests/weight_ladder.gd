extends SceneTree
## Проверка лестницы: godot --headless -s tests/weight_ladder.gd
var bad := 0
func ok(name: String, yes: bool, info = "") -> void:
	if not yes: bad += 1
	print("  да " if yes else "НЕТ  ", name, "" if yes else "  <- %s" % [info])

func fresh(change := {}) -> WeightLadder:
	var l := WeightLadder.new()
	l.keep = false
	for k in change: l.set(k, change[k])
	return l

func _init() -> void:
	var l := fresh()
	l.result(8, [], 1)
	ok("новичок за последнее место ничего не теряет", l.points == 0 and l.rank == 0)
	ok("обидчик приходит в следующий бой первым", l.foe == 1 and l.next[0] == 1 and l.next.size() == 3, l.next)
	var r := l.result(1, [1, 0], -1)
	ok("победа, двое выбитых и реванш: 30 + 10 + 8", l.points == 48 and l.rank == 1 and l.foe == -1, l.points)
	ok("новый ранг открыл ядро", l.has_core(1) and not l.has_core(2) and r.rank_to == 1)
	l.result(1, [], -1)
	ok("вторая победа подряд: ещё +5", l.points == 48 + 35, l.points)
	l = fresh({"points": 182, "rank": 3})
	l.result(8, [], -1)
	ok("ниже своего ранга не падаешь", l.points == 180 and l.rank == 3, l.points)
	l = fresh({"points": 250, "rank": 3})
	l.result(8, [], 0)
	ok("внутри ранга за последнее место минус 6", l.points == 244, l.points)
	l = fresh()
	l.result(5, [-1, -1], -1)
	ok("подмастерья: очки дают, шлемов и обид нет", l.points == 5 + 10 and l.taken.max() == 0 and l.foe == -1, [l.points, l.taken, l.foe])
	ok("за каждое из восьми мест очков не больше, чем за место выше", range(7).all(func(i): return WeightLadder.PRIZE[i] > WeightLadder.PRIZE[i + 1] and WeightLadder.EARLY[i] >= WeightLadder.EARLY[i + 1]))
	l = fresh({"points": 250, "rank": 3})
	l.result(2, [], -1, false)
	ok("отсиделся до второго места без единого удара: очков нет", l.points == 250, l.points)
	l = fresh({"taken": [4, 0, 0, 0, 0, 0, 0, 0]})
	r = l.result(2, [0], -1)
	ok("пятый раз выбил - шлем твой", r.helms == [0] and l.has_helm(1) and not l.has_helm(2))
	l = fresh({"points": 1070, "rank": 8})
	l.result(1, [], -1)
	l.result(1, [], -1)
	ok("вершина: дальше некуда, но ничего не ломается", l.rank == 9 and l.top() == -1 and l.has_metal(4))
	# лиги
	var cups := {}
	for i in 10: cups[WeightLadder.league(i)] = cups.get(WeightLadder.league(i), 0) + 1
	ok("пять лиг по два ранга", cups.size() == 5 and cups.values().all(func(k): return k == 2) and WeightLadder.LEAGUES.size() == 5, cups)
	l = fresh({"points": 95, "rank": 1})
	ok("до Портовой лиги док закрыт", not l.has_arena(3) and not l.has_arena(2))
	r = l.result(1, [], -1)
	ok("Портовая лига открывает док и медь, следующий бой сразу в доке", l.rank == 2 and l.has_arena(3) and l.has_metal(1) and l.arena == 3 and not l.has_arena(2), [l.rank, l.arena])
	l = fresh({"points": 530, "rank": 5})
	l.result(1, [], -1)
	ok("Полярная лига открывает Ледяную кузню", l.rank == 6 and WeightLadder.league(l.rank) == 3 and l.has_arena(4) and l.has_core(3) and l.arena == 4, [l.rank, l.arena])
	var far := fresh()
	ok("кто уже выше Полярной лиги, у того кузня открыта сразу", far.unpack('{"points":900,"rank":8,"shop":false}') and far.has_arena(4))
	var all := {}
	for q in WeightLadder.RANKS:
		for g: Array in q[3]: all["%s%d" % g] = all.get("%s%d" % g, 0) + 1
	ok("каждая награда лестницы одна и ровно раз", all.size() == 11 and all.values().all(func(k): return k == 1), all)
	var old := fresh()
	ok("запись версии 5: Цех, открытый на 4-м ранге, остаётся", old.unpack('{"points":200,"rank":3,"arena":2}') and old.shop and old.has_arena(2) and old.arena == 2)
	var again := fresh()
	ok("и после новой записи тоже", again.unpack(old.pack()) and again.has_arena(2))
	var low := fresh()
	ok("а новичку Цех раньше времени не открыт", low.unpack('{"points":120,"rank":2,"arena":2}') and not low.has_arena(2) and low.arena == 0)
	var now := fresh({"points": 200, "rank": 3})
	ok("у новой записи Цех открывает 5-й ранг", low.unpack(now.pack()) and not low.has_arena(2))
	var fair := true
	for n in 300:
		l = fresh({"rank": n % 10, "points": WeightLadder.RANKS[n % 10][1], "foe": (n % 9) - 1, "arena": n % 5})
		l.draw_next()
		var three := {}
		for i in l.next: three[i] = true
		if three.size() != 3 or not l.has_arena(l.arena) or l.next.any(func(i): return WeightLadder.RIVALS[i].from > l.rank and i != l.foe): fair = false
	ok("всегда трое разных соперников по рангу и открытая арена", fair)
	l = fresh({"points": 333, "rank": 4, "helm": 3, "taken": [1, 2, 3, 4, 5, 6, 7, 8]})
	var m := fresh()
	ok("запись читается обратно", m.unpack(l.pack()) and m.points == 333 and m.taken == l.taken and m.helm == 3)
	ok("порченая запись не роняет игру", not m.unpack("{чушь") and not m.unpack("") and not m.unpack("[1]") and m.unpack("{\"points\":5,\"rank\":99,\"next\":[9,-4,2],\"taken\":7,\"foe\":44}") and m.rank == 9 and m.next[0] == 7 and m.taken.size() == 8)
	for i in WeightLadder.RIVALS.size():
		var b := WeightBot.new(1, 1, 0.5)
		for k: String in WeightLadder.RIVALS[i].style:
			if not k in b: ok("характер %s понятен боту" % WeightLadder.RIVALS[i].name, false, k)
	# сколько боёв до вершины у того, кто выигрывает 40 %
	seed(1)
	var need := []
	for n in 200:
		l = fresh()
		while l.rank < 9:
			var place := 1 if randf() < 0.3 else randi_range(2, 8)
			l.result(place, [0] if randf() < 0.6 else [], 0 if place > 1 else -1)
		need.append(l.fights)
	need.sort()
	print("     (боёв до «Чемпиона» при 30 %% побед: %d, у половины от %d до %d)" % [need[100], need[50], need[150]])
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit(mini(bad, 1))
