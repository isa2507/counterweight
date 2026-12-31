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
	ok("победа, двое выбитых и реванш: 30 + 14 + 8", l.points == 52 and l.rank == 1 and l.foe == -1, l.points)
	ok("новый ранг открыл ядро", l.has_core(1) and not l.has_core(2) and r.rank_to == 1)
	l.result(1, [], -1)
	ok("вторая победа подряд: ещё +5", l.points == 52 + 35, l.points)
	l = fresh({"points": 182, "rank": 3})
	l.result(8, [], -1)
	ok("ниже своего ранга не падаешь", l.points == 180 and l.rank == 3, l.points)
	l = fresh({"points": 250, "rank": 3})
	l.result(8, [], 0)
	ok("внутри ранга за последнее место минус 6", l.points == 244, l.points)
	l = fresh()
	l.result(5, [-1, -1], -1)
	ok("подмастерья: очки дают, шлемов и обид нет", l.points == 5 + WeightLadder.KILL * 2 and l.taken.max() == 0 and l.foe == -1, [l.points, l.taken, l.foe])
	ok("за каждое из восьми мест очков не больше, чем за место выше", range(7).all(func(i): return WeightLadder.PRIZE[i] > WeightLadder.PRIZE[i + 1] and WeightLadder.EARLY[i] >= WeightLadder.EARLY[i + 1]))
	ok("охота дороже пряток: четвёртое место с двумя выбитыми против второго без них", WeightLadder.PRIZE[3] + 2 * WeightLadder.KILL > WeightLadder.PRIZE[1])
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
	ok("каждая награда лестницы одна и ровно раз", all.size() == 12 and all.values().all(func(k): return k == 1), all)
	var old := fresh()
	ok("запись версии 5: Цех, открытый на 4-м ранге, остаётся в свободном бою, а за очки бьются в своём доке", old.unpack('{"points":200,"rank":3,"arena":2}') and old.shop and old.has_arena(2) and old.arena == 3)
	var again := fresh()
	ok("и после новой записи тоже", again.unpack(old.pack()) and again.has_arena(2))
	var low := fresh()
	ok("а новичку Цех раньше времени не открыт", low.unpack('{"points":120,"rank":2,"arena":2}') and not low.has_arena(2) and low.arena == 3)
	var now := fresh({"points": 200, "rank": 3})
	ok("у новой записи Цех открывает 5-й ранг", low.unpack(now.pack()) and not low.has_arena(2))
	var home := true
	for n in 10:
		l = fresh({"rank": n, "points": WeightLadder.RANKS[n][1], "arena": 2})
		l.draw_next()
		var back := fresh()
		home = home and l.arena == WeightLadder.HOME[n / 2] and l.has_arena(l.arena) and back.unpack(l.pack()) and back.arena == l.arena
	ok("бой за очки всегда на арене своей лиги, и она открыта", home)
	var early := fresh()
	ok("«Сердце горна» из записи до 20-й версии остаётся открытым", early.unpack('{"points":0,"rank":0,"arena":0}') and early.has_arena(0) and early.arena == 1 and low.unpack(early.pack()) and low.has_arena(0))
	ok("а новичку откроется с Обсидиановой лигой", not fresh().has_arena(0) and fresh({"rank": 8}).has_arena(0))
	# сундуки и скины
	var pool := WeightSkins.pool()
	ok("в сундуках 14 разных вещей, у каждой своё имя", pool.size() == 14 and pool.all(func(w: String) -> bool: return pool.count(w) == 1 and WeightSkins.title(w) != "" and WeightSkins.KINDS.has(WeightSkins.kind(w))), pool)
	l = fresh()
	ok("поражение без сундука, победа с сундуком", not l.result(2, [], -1).chest and l.chests == 0 and l.result(1, [], -1).chest and l.chests == 1)
	ok("закрытую вещь не надеть", not l.has_suit(1) and not l.has_cloth(1) and not l.has_metal(5) and l.has_suit(0) and l.has_cloth(0))
	var got := []
	var empty := 0
	for n in 6000:                                   # каждая победа приносит сундук или ничего, пустых не бывает
		if not l.grant(): continue
		var what := l.open_chest()
		if what == "": empty += 1
		else: got.append(what)
	while l.chests > 0: got.append(l.open_chest())
	ok("повторов нет, собирается всё, потом сундуков не дают", got.size() == 14 + WeightSkins.crafts().size() and got.all(func(w: String) -> bool: return got.count(w) == 1) and empty == 0 and l.chests == 0 and l.sure == 0 and l.lots().is_empty() and l.crafts().is_empty() and not l.grant() and l.open_chest() == "", got)
	if WeightView.PC:                                # способность: одна победа из двенадцати, без гарантии
		seed(5)
		var hits := 0
		var wins_ := 0
		for n in 400:
			var one := fresh()
			for m in 20:
				wins_ += 1
				if one.grant() and WeightSkins.kind(one.open_chest()) == "trick": hits += 1
		ok("способность приходит в среднем раз в двенадцать побед, и после всех вещей тоже", absf(hits / float(wins_) * 12.0 - 1.0) < 0.10, hits / float(wins_) * 12.0)
		var bare := fresh()
		bare.trick = 4
		var back_ := fresh()
		ok("чужую способность из порченой записи не взять, свою запись помнит", back_.unpack(bare.pack()) and back_.trick == -1 and not back_.has_trick(4) and not back_.has_trick(-1))
		bare.skins = ["trick_4"]
		ok("выбранная способность переживает запись", back_.unpack(bare.pack()) and back_.trick == 4 and back_.has_trick(4))
		ok("у каждого соперника две свои способности, и все двенадцать где-то встретятся", WeightLadder.RIVALS.all(func(r: Dictionary) -> bool: return r.feats.size() == 2 and r.feats[0] != r.feats[1]) and range(Trick.NAMES.size()).all(func(k: int) -> bool: return WeightLadder.RIVALS.any(func(r: Dictionary) -> bool: return r.feats.has(k))))
		var fell := []
		fell.resize(12)
		fell.fill(0)
		for n in 2400:
			var one := fresh()
			fell[WeightSkins.number(one.draw_lot())] += 1
		ok("первая способность: лотерея, у всех двенадцати шанс равный", fell.min() > 150 and fell.max() < 250, fell)
		var first := fresh()
		var drew := first.owed()
		var what_ := first.draw_lot()
		ok("лотерея одна: способность сразу выбрана, второй раз не дают", drew and first.trick == WeightSkins.number(what_) and first.skins == [what_] and not first.owed() and first.draw_lot() == "")
		ok("после записи лотерея не повторяется", back_.unpack(first.pack()) and not back_.owed() and back_.trick == first.trick)
		first = fresh()
		first.unlock(true)
		ok("пока в мастерской всё открыто, лотереи нет", not first.owed())
	l = fresh()
	for n in 40: l.grant()
	ok("невскрытых сундуков не больше, чем того, что в них лежит", l.chests - l.sure == 14 and l.sure <= WeightSkins.crafts().size())
	l.open_chest()
	l.wear(l.skins[0])
	var twin := fresh()
	ok("сундуки, вещи и надетое переживают запись", twin.unpack(l.pack()) and twin.chests == l.chests and twin.sure == l.sure and twin.trick == l.trick and twin.skins == l.skins and [twin.suit, twin.cloth, twin.metal] == [l.suit, l.cloth, l.metal])
	twin = fresh()
	ok("чужая вещь из порченой записи не надевается, незнакомая не теряется", twin.unpack('{"points":5,"suit":3,"cloth":9,"metal":7,"skins":["wing_4",7,null],"chests":999}') and [twin.suit, twin.cloth, twin.metal] == [0, 0, 0] and twin.skins == ["wing_4"] and twin.chests == 14 and JSON.parse_string(twin.pack()).skins == ["wing_4"], [twin.suit, twin.cloth, twin.metal, twin.skins, twin.chests])
	var fair := true
	for n in 300:
		l = fresh({"rank": n % 10, "points": WeightLadder.RANKS[n % 10][1], "foe": (n % 9) - 1, "arena": n % 5})
		l.draw_next()
		var heads := WeightLadder.heads(n % 9, Array(l.next) + [-1, -1, -1, -1])
		if heads.size() != 8 or range(9).any(func(i: int) -> bool: return heads.count(i) > 1 + int(i == n % 9 and i > 0 and l.next.has(i - 1))): fair = false
		var three := {}
		for i in l.next: three[i] = true
		if three.size() != 3 or not l.has_arena(l.arena) or l.next.any(func(i): return WeightLadder.RIVALS[i].from > l.rank and i != l.foe): fair = false
	ok("всегда трое разных соперников по рангу, открытая арена и разные головы", fair)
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
